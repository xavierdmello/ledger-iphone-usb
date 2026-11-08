// Home-screen portfolio: native balance, custom ERC-20 tokens, and sending, all through the Ledger.

import SwiftUI

struct Token: Codable, Identifiable, Hashable {
    var id: String { "\(chainId):\(address.lowercased())" }
    let chainId: UInt64
    let address: String
    let symbol: String
    let decimals: Int
}

@MainActor
final class PortfolioModel: ObservableObject {
    @Published private(set) var tokens: [Token] = []
    @Published private(set) var balances: [String: String] = [:]   // key: "native" or token id; hex base units
    @Published var error: String?
    private static let key = "portfolioTokens"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Token].self, from: data) {
            tokens = saved
        }
    }

    func tokens(on chain: Chain) -> [Token] { tokens.filter { $0.chainId == chain.id } }

    func refresh(account: String, chain: Chain) async {
        var next: [String: String] = [:]
        if let hex = try? await RPC.call(chain, "eth_getBalance", [account, "latest"]) as? String { next["native"] = hex }
        for t in tokens(on: chain) {
            let data = "0x70a08231" + String(repeating: "0", count: 24) + EthCodec.strip0x(account).lowercased()
            if let hex = try? await RPC.call(chain, "eth_call", [["to": t.address, "data": data], "latest"]) as? String {
                next[t.id] = hex
            }
        }
        balances = next
    }

    /// Reads symbol() and decimals() from the contract and saves the token for this network.
    func addToken(_ address: String, chain: Chain) async {
        let addr = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let bytes = EthCodec.dataBytes(addr), bytes.count == 20 else { error = "That isn't a token contract address."; return }
        do {
            let decHex = try await RPC.call(chain, "eth_call", [["to": addr, "data": "0x313ce567"], "latest"]) as? String ?? "0x"
            let symHex = try await RPC.call(chain, "eth_call", [["to": addr, "data": "0x95d89b41"], "latest"]) as? String ?? "0x"
            guard let decimals = EthCodec.uint64(String(EthCodec.strip0x(decHex).suffix(16))), decimals <= 36 else {
                error = "No ERC-20 token found at that address on \(chain.name)."
                return
            }
            let token = Token(chainId: chain.id, address: addr, symbol: Self.decodeString(symHex) ?? "TOKEN", decimals: Int(decimals))
            if !tokens.contains(where: { $0.id == token.id }) { tokens.append(token); save() }
        } catch {
            self.error = "Couldn't read that token on \(chain.name)."
        }
    }

    func remove(_ token: Token) {
        tokens.removeAll { $0.id == token.id }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tokens) { UserDefaults.standard.set(data, forKey: Self.key) }
    }

    /// ABI-encoded string, or a bytes32 symbol (older tokens like MKR).
    static func decodeString(_ hex: String) -> String? {
        guard let b = EthCodec.dataBytes(hex), !b.isEmpty else { return nil }
        if b.count >= 64, let len = EthCodec.uint64(EthCodec.hex(Array(b[32..<64]))), len < 64, b.count >= 64 + Int(len) {
            return String(bytes: b[64..<(64 + Int(len))], encoding: .utf8)
        }
        let trimmed = b.prefix(32).filter { $0 != 0 }
        return String(bytes: trimmed, encoding: .utf8)
    }
}

/// Assets card on the home screen.
struct AssetsCard: View {
    @ObservedObject var wallet: WalletModel
    @ObservedObject var portfolio: PortfolioModel
    @State private var adding = false
    @State private var newToken = ""
    @State private var sending: SendAsset?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Assets on \(wallet.chain.name)").font(.headline)
                Spacer()
                Button { adding = true } label: { Image(systemName: "plus.circle") }
                    .accessibilityLabel("Add token")
            }
            row(symbol: wallet.chain.symbol, balance: portfolio.balances["native"], decimals: 18) {
                sending = SendAsset(symbol: wallet.chain.symbol, decimals: 18, token: nil)
            }
            ForEach(portfolio.tokens(on: wallet.chain)) { t in
                row(symbol: t.symbol, balance: portfolio.balances[t.id], decimals: t.decimals) {
                    sending = SendAsset(symbol: t.symbol, decimals: t.decimals, token: t.address)
                }
                .contextMenu { Button("Remove", role: .destructive) { portfolio.remove(t) } }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .task(id: "\(wallet.account ?? "")-\(wallet.chain.id)-\(portfolio.tokens.count)") {
            if let a = wallet.account { await portfolio.refresh(account: a, chain: wallet.chain) }
        }
        .alert("Add a token on \(wallet.chain.name)", isPresented: $adding) {
            TextField("Token contract address (0x…)", text: $newToken)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Add") { let a = newToken; newToken = ""; Task { await portfolio.addToken(a, chain: wallet.chain) } }
            Button("Cancel", role: .cancel) { newToken = "" }
        }
        .alert("Token", isPresented: Binding(get: { portfolio.error != nil }, set: { if !$0 { portfolio.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(portfolio.error ?? "") }
        .sheet(item: $sending) { asset in
            SendSheet(wallet: wallet, portfolio: portfolio, asset: asset)
        }
    }

    private func row(symbol: String, balance: String?, decimals: Int, send: @escaping () -> Void) -> some View {
        HStack {
            Text(symbol).font(.body.bold())
            Spacer()
            Text(balance.map { EthCodec.formatUnits(hex: $0, decimals: decimals) } ?? "…")
                .font(.body.monospacedDigit())
            Button("Send", action: send)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(wallet.account == nil)
        }
    }
}

struct SendAsset: Identifiable {
    var id: String { (token ?? "native") + symbol }
    let symbol: String
    let decimals: Int
    let token: String?
}

struct SendSheet: View {
    @ObservedObject var wallet: WalletModel
    @ObservedObject var portfolio: PortfolioModel
    let asset: SendAsset
    @Environment(\.dismiss) private var dismiss
    @State private var to = ""
    @State private var amount = ""
    @State private var sending = false
    @State private var result: String?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Send \(asset.symbol) on \(wallet.chain.name)") {
                    TextField("Recipient address (0x…)", text: $to)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                    TextField("Amount", text: $amount)
                        .keyboardType(.decimalPad)
                }
                Section {
                    Button(sending ? "Review on your Ledger…" : "Send") { Task { await send() } }
                        .disabled(sending || to.isEmpty || amount.isEmpty)
                } footer: {
                    Text("You'll confirm the recipient and amount on the Ledger's screen.")
                }
                if let result {
                    Section("Sent") {
                        Text(result).font(.caption.monospaced()).textSelection(.enabled)
                        if let explorer = wallet.chain.explorer, let url = URL(string: "\(explorer)/tx/\(result)") {
                            Link("View on explorer", destination: url)
                        }
                    }
                }
                if let error { Section { Text(error).foregroundColor(.red) } }
            }
            .navigationTitle("Send")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(result == nil ? "Cancel" : "Done") { dismiss() } } }
        }
    }

    private func send() async {
        error = nil
        let recipient = to.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let bytes = EthCodec.dataBytes(recipient), bytes.count == 20 else { error = "That isn't a valid address."; return }
        guard let units = EthCodec.parseUnits(amount, decimals: asset.decimals), !units.isEmpty else {
            error = "Enter an amount above zero."
            return
        }
        sending = true
        defer { sending = false }
        do {
            result = try await wallet.send(to: recipient, amount: units, token: asset.token)
            if let a = wallet.account { await portfolio.refresh(account: a, chain: wallet.chain) }
        } catch let e as ProviderError {
            error = e.message
        } catch {
            self.error = error.localizedDescription
        }
    }
}

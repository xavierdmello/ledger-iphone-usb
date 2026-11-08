// New-tab home screen: search, dApp tiles (long-press to remove, + to add), wallet card.

import SwiftUI

struct Tile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    /// nil for built-in actions (WalletConnect).
    var url: String?
    var action: String?

    static let walletConnectAction = "walletconnect"

    static let defaults: [Tile] = [
        Tile(name: "WalletConnect", url: nil, action: walletConnectAction),
        Tile(name: "Uniswap", url: "https://app.uniswap.org"),
        Tile(name: "MetaMask Portfolio", url: "https://app.metamask.io"),
        Tile(name: "Zerion", url: "https://app.zerion.io"),
        Tile(name: "Aave", url: "https://app.aave.com"),
        Tile(name: "OpenSea", url: "https://opensea.io"),
        Tile(name: "Etherscan", url: "https://etherscan.io"),
        Tile(name: "DeBank", url: "https://debank.com"),
    ]
}

@MainActor
final class TileStore: ObservableObject {
    @Published var tiles: [Tile] { didSet { save() } }
    private static let key = "homeTiles"

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Tile].self, from: data) {
            tiles = saved
        } else {
            tiles = Tile.defaults
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(tiles) { UserDefaults.standard.set(data, forKey: Self.key) }
    }
}

struct HomeView: View {
    @ObservedObject var browser: BrowserModel
    @ObservedObject var wallet: WalletModel
    @ObservedObject var tiles: TileStore
    @ObservedObject var portfolio: PortfolioModel
    let openWalletConnect: () -> Void

    @State private var search = ""
    @State private var balance: String?
    @State private var addingTile = false
    @State private var newName = ""
    @State private var newURL = ""

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                TextField("Search Google or enter address", text: $search)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.webSearch)
                    .submitLabel(.go)
                    .onSubmit { browser.load(search); search = "" }
                    .padding(.top, 24)

                walletCard

                if wallet.account != nil {
                    AssetsCard(wallet: wallet, portfolio: portfolio)
                }

                Text("dApps").font(.headline).frame(maxWidth: .infinity, alignment: .leading)

                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(tiles.tiles) { tile in
                        Button { open(tile) } label: { TileView(tile: tile) }
                            .buttonStyle(.plain)
                            .contextMenu {
                                Button("Remove", role: .destructive) { tiles.tiles.removeAll { $0.id == tile.id } }
                            }
                    }
                    Button { addingTile = true } label: {
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemBackground))
                                .frame(width: 58, height: 58)
                                .overlay(Image(systemName: "plus").font(.title2))
                            Text("Add").font(.caption).lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .task(id: "\(wallet.account ?? "")-\(wallet.chain.id)") { await refreshBalance() }
        .alert("Add a site", isPresented: $addingTile) {
            TextField("Name", text: $newName)
            TextField("Address, e.g. app.aave.com", text: $newURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Add") { addTile() }
            Button("Cancel", role: .cancel) { newName = ""; newURL = "" }
        }
    }

    private var walletCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Ledger", systemImage: "cable.connector")
                    .font(.headline)
                Spacer()
                Menu {
                    ForEach(wallet.chains) { c in
                        Button { wallet.switchChain(to: c) } label: {
                            if c == wallet.chain { Label(c.name, systemImage: "checkmark") } else { Text(c.name) }
                        }
                    }
                } label: {
                    Label(wallet.chain.name, systemImage: "network").font(.subheadline)
                }
            }
            if let account = wallet.account {
                Button { UIPasteboard.general.string = account } label: {
                    HStack(spacing: 6) {
                        Text("\(account.prefix(8))…\(account.suffix(6))").font(.body.monospaced())
                        Image(systemName: "doc.on.doc").font(.caption)
                    }
                }
                .buttonStyle(.plain)
                Text(balance.map { "\($0) \(wallet.chain.symbol)" } ?? "…")
                    .font(.title2.bold())
            } else {
                Text("Connect your Ledger to see your address and balance.")
                    .font(.subheadline).foregroundColor(.secondary)
                Button("Connect Ledger") { Task { try? await wallet.connectWallet() } }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func open(_ tile: Tile) {
        if tile.action == Tile.walletConnectAction { openWalletConnect(); return }
        if let url = tile.url { browser.load(url) }
    }

    private func addTile() {
        var url = newURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return }
        if !url.contains("://") { url = "https://" + url }
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        tiles.tiles.append(Tile(name: name.isEmpty ? (URL(string: url)?.host ?? url) : name, url: url))
        newName = ""
        newURL = ""
    }

    private func refreshBalance() async {
        balance = nil
        guard let account = wallet.account else { return }
        if let hex = try? await RPC.call(wallet.chain, "eth_getBalance", [account, "latest"]) as? String {
            let full = EthCodec.ethString(hexWei: hex)
            // Keep at most 6 decimals for the card.
            if let dot = full.firstIndex(of: "."), let end = full.index(dot, offsetBy: 7, limitedBy: full.endIndex) {
                balance = String(full[..<end])
            } else {
                balance = full
            }
        }
    }
}

/// A site's own icon: apple-touch-icon first, then favicon.ico, then its first letter.
struct TileView: View {
    let tile: Tile

    var body: some View {
        VStack(spacing: 6) {
            icon
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            Text(tile.name).font(.caption).lineLimit(1)
        }
    }

    @ViewBuilder private var icon: some View {
        if tile.action == Tile.walletConnectAction {
            RoundedRectangle(cornerRadius: 14).fill(Color.blue)
                .overlay(Image(systemName: "qrcode.viewfinder").font(.title).foregroundColor(.white))
        } else if let host = tile.url.flatMap(URL.init(string:))?.host {
            AsyncImage(url: URL(string: "https://\(host)/apple-touch-icon.png")) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else if case .failure = phase {
                    AsyncImage(url: URL(string: "https://\(host)/favicon.ico")) { p in
                        if let image = p.image {
                            image.resizable().scaledToFit().padding(10).background(Color(.secondarySystemBackground))
                        } else {
                            letter
                        }
                    }
                } else {
                    Color(.secondarySystemBackground)
                }
            }
        } else {
            letter
        }
    }

    private var letter: some View {
        RoundedRectangle(cornerRadius: 14).fill(Color(.tertiarySystemFill))
            .overlay(Text(String(tile.name.prefix(1))).font(.title2.bold()))
    }
}

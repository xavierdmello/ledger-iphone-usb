// Answers EIP-1193 requests from web pages. Signing goes to the Ledger; reads go to the chain's RPC.

import Foundation
import SwiftUI

@MainActor
final class WalletModel: ObservableObject {
    @Published var chain: Chain
    @Published private(set) var chains: [Chain]

    init() {
        // Networks added by sites, and the last selected network, survive relaunches.
        let custom = (UserDefaults.standard.data(forKey: "customChains"))
            .flatMap { try? JSONDecoder().decode([Chain].self, from: $0) } ?? []
        let all = Chain.builtIn + custom.filter { c in !Chain.builtIn.contains { $0.id == c.id } }
        chains = all
        let saved = UInt64(UserDefaults.standard.string(forKey: "selectedChain") ?? "")
        chain = all.first { $0.id == saved } ?? .sepolia
    }
    @Published private(set) var account: String?
    @Published private(set) var connectedOrigins: Set<String> = []
    /// Shown while the Ledger is busy, e.g. "Review the transaction on your Ledger".
    @Published private(set) var ledgerTask: String?
    @Published private(set) var ledgerTaskStart: Date?
    /// Set while waiting for the user to plug in, unlock, or open the Ethereum app. Shown as a card with Cancel.
    @Published private(set) var ledgerWait: String?
    private var ledgerWaitCancelled = false
    @Published var approval: ApprovalRequest?

    /// A yes/no question for the user, shown as a native alert.
    struct ApprovalRequest: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let confirm: String
        let decide: (Bool) -> Void
    }

    /// Set by the browser so events reach the page's provider.
    var emit: ((_ event: String, _ value: Any) -> Void)?
    /// MetaMask compatibility mode: report a MetaMask-style client version so MetaMask-only sites accept us.
    var metaMaskCompat = false

    private let ledger = LedgerDevice.shared

    // Methods handled locally; anything else read-only is forwarded to the RPC.
    private static let forwardPrefixes = ["eth_", "net_", "web3_"]
    private static let blocked: Set<String> = ["eth_sign", "eth_signTransaction", "eth_sendRawTransaction",
                                               "eth_signTypedData", "eth_signTypedData_v1",
                                               "eth_subscribe", "eth_unsubscribe"]

    /// `chainOverride` is used by WalletConnect, where each request names its own chain.
    func handle(method: String, params: [Any], origin: String, chainOverride: Chain? = nil) async throws -> Any {
        let chain = chainOverride ?? self.chain
        switch method {
        case "eth_chainId":
            return chain.hexId
        case "net_version":
            return String(chain.id)
        case "web3_clientVersion":
            return metaMaskCompat ? "MetaMask/v12.20.0 (Ledger USB)" : "LedgerUSB/v0.1.0"
        case "wallet_getSnaps":
            return [String: Any]()
        case "eth_accounts":
            guard connectedOrigins.contains(origin), let account else { return [String]() }
            return [account]
        case "eth_requestAccounts":
            return [try await connect(origin: origin)]
        case "wallet_requestPermissions":
            _ = try await connect(origin: origin)
            return [["parentCapability": "eth_accounts"]]
        case "wallet_getPermissions":
            return connectedOrigins.contains(origin) ? [["parentCapability": "eth_accounts"]] : [[String: Any]]()
        case "wallet_revokePermissions":
            connectedOrigins.remove(origin)
            return NSNull()
        case "wallet_switchEthereumChain":
            guard let p = params.first as? [String: Any], let hex = p["chainId"] as? String,
                  let id = EthCodec.uint64(hex) else { throw ProviderError.invalidParams("chainId missing") }
            guard let c = chains.first(where: { $0.id == id }) else { throw ProviderError.unknownChain(hex) }
            switchChain(to: c)
            return NSNull()
        case "wallet_addEthereumChain":
            guard let p = params.first as? [String: Any] else { throw ProviderError.invalidParams("chain missing") }
            try await addChain(p, origin: origin)
            return NSNull()
        case "eth_sendTransaction":
            try requireConnected(origin)
            guard let tx = params.first as? [String: Any] else { throw ProviderError.invalidParams("transaction missing") }
            return try await sendTransaction(tx, on: chain)
        case "personal_sign":
            try requireConnected(origin)
            return try await personalSign(params)
        case "eth_signTypedData_v4", "eth_signTypedData_v3":
            try requireConnected(origin)
            return try await signTypedData(params, on: chain)
        default:
            if Self.blocked.contains(method) { throw ProviderError.unsupported(method) }
            guard Self.forwardPrefixes.contains(where: { method.hasPrefix($0) }) else {
                throw ProviderError.unsupported(method)
            }
            return try await RPC.call(chain, method, params)
        }
    }

    func switchChain(to c: Chain) {
        guard c != chain else { return }
        chain = c
        UserDefaults.standard.set(String(c.id), forKey: "selectedChain")
        emit?("chainChanged", c.hexId)
    }

    func disconnectAll() {
        connectedOrigins.removeAll()
        emit?("accountsChanged", [String]())
    }

    /// Reads the account from the Ledger without connecting any site (home screen "Connect Ledger").
    @discardableResult
    func connectWallet() async throws -> String {
        let addr = try await withLedger("Reading your address from the Ledger") {
            try await self.ledger.address()
        }
        account = addr
        return addr
    }

    /// Sends from the home screen: the native token, or an ERC-20 when `token` is set. Amounts are raw base units.
    func send(to: String, amount: [UInt8], token: String?) async throws -> String {
        let from: String
        if let a = account { from = a } else { from = try await connectWallet() }
        var tx: [String: Any] = ["from": from]
        if let token {
            guard let recipient = EthCodec.dataBytes(to), recipient.count == 20 else { throw ProviderError.invalidParams("bad recipient") }
            // transfer(address,uint256)
            let data = [0xa9, 0x05, 0x9c, 0xbb] + [UInt8](repeating: 0, count: 12) + recipient
                + [UInt8](repeating: 0, count: 32 - amount.count) + amount
            tx["to"] = token
            tx["data"] = "0x" + EthCodec.hex(data)
        } else {
            tx["to"] = to
            tx["value"] = "0x" + (amount.isEmpty ? "0" : EthCodec.hex(amount))
        }
        return try await sendTransaction(tx, on: chain)
    }

    /// Lets a non-browser origin (a WalletConnect session) sign without going through eth_requestAccounts.
    func authorize(origin: String) { connectedOrigins.insert(origin) }
    func revoke(origin: String) { connectedOrigins.remove(origin) }

    // MARK: approvals

    private func ask(_ title: String, _ message: String, confirm: String) async -> Bool {
        let ok = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
            approval = ApprovalRequest(title: title, message: message, confirm: confirm) { cont.resume(returning: $0) }
        }
        approval = nil
        return ok
    }

    /// wallet_addEthereumChain. The site supplies the RPC, so the user confirms it, and the RPC must report the same chain id.
    private func addChain(_ p: [String: Any], origin: String) async throws {
        guard let hex = p["chainId"] as? String, let id = EthCodec.uint64(hex), id > 0 else {
            throw ProviderError.invalidParams("chainId missing")
        }
        if let existing = chains.first(where: { $0.id == id }) {
            switchChain(to: existing)
            return
        }
        guard let urlString = (p["rpcUrls"] as? [String])?.first, let url = URL(string: urlString),
              url.scheme == "https" else { throw ProviderError.invalidParams("an https rpcUrl is required") }
        let name = (p["chainName"] as? String).map { String($0.prefix(40)) } ?? "Chain \(id)"
        let explorer = (p["blockExplorerUrls"] as? [String])?.first
        let symbol = ((p["nativeCurrency"] as? [String: Any])?["symbol"] as? String).map { String($0.prefix(10)) } ?? "ETH"
        let candidate = Chain(id: id, name: name, rpc: url, explorer: explorer, symbol: symbol)
        guard try await RPC.quantity(candidate, "eth_chainId", []) == id else {
            throw ProviderError.invalidParams("rpcUrl reports a different chain id")
        }
        let ok = await ask("Add \(name)?",
                           "\(origin) wants to add chain \(id) using \(url.host ?? urlString). That server will see your address and handle your transactions.",
                           confirm: "Add and switch")
        guard ok else { throw ProviderError.rejected() }
        chains.append(candidate)
        let custom = chains.filter { c in !Chain.builtIn.contains { $0.id == c.id } }
        if let data = try? JSONEncoder().encode(custom) { UserDefaults.standard.set(data, forKey: "customChains") }
        switchChain(to: candidate)
    }

    // MARK: connect

    private func requireConnected(_ origin: String) throws {
        guard connectedOrigins.contains(origin), account != nil else { throw ProviderError.unauthorized }
    }

    private func connect(origin: String) async throws -> String {
        if connectedOrigins.contains(origin), let account { return account }
        // No prompt: connecting only shares the address; every signature is approved on the Ledger.
        let addr = try await withLedger("Reading your address from the Ledger") {
            try await self.ledger.address()
        }
        account = addr
        connectedOrigins.insert(origin)
        emit?("accountsChanged", [addr])
        return addr
    }

    // MARK: signing

    private func sendTransaction(_ tx: [String: Any], on chain: Chain) async throws -> String {
        guard let account else { throw ProviderError.unauthorized }
        if let from = tx["from"] as? String, from.lowercased() != account.lowercased() {
            throw ProviderError.invalidParams("from \(from) isn't the connected Ledger account")
        }
        if let cid = tx["chainId"] as? String, EthCodec.uint64(cid) != chain.id {
            throw ProviderError.invalidParams("chainId \(cid) doesn't match the selected network \(chain.hexId)")
        }

        func field(_ key: String) throws -> [UInt8]? {
            guard let s = tx[key] as? String else { return nil }
            guard let b = EthCodec.quantityBytes(s) else { throw ProviderError.invalidParams("bad \(key)") }
            return b
        }
        let to: [UInt8]
        if let t = tx["to"] as? String, !t.isEmpty {
            guard let b = EthCodec.dataBytes(t), b.count == 20 else { throw ProviderError.invalidParams("bad to") }
            to = b
        } else {
            to = []
        }
        let value = try field("value") ?? []
        let dataHex = (tx["data"] as? String) ?? (tx["input"] as? String) ?? "0x"
        guard let data = EthCodec.dataBytes(dataHex) else { throw ProviderError.invalidParams("bad data") }

        let nonce: [UInt8]
        if let n = try field("nonce") {
            nonce = n
        } else {
            nonce = EthCodec.minimal(try await RPC.quantity(chain, "eth_getTransactionCount", [account, "pending"]))
        }

        let gas: [UInt8]
        if let g = try field("gas") ?? field("gasLimit") {
            gas = g
        } else {
            var call: [String: Any] = ["from": account, "data": "0x" + EthCodec.hex(data)]
            if !to.isEmpty { call["to"] = "0x" + EthCodec.hex(to) }
            if !value.isEmpty { call["value"] = "0x" + EthCodec.hex(value) }
            let est = try await RPC.quantity(chain, "eth_estimateGas", [call])
            gas = EthCodec.minimal(est + est / 5)
        }

        let tip: [UInt8], maxFee: [UInt8]
        if let mf = try field("maxFeePerGas") {
            maxFee = mf
            tip = try field("maxPriorityFeePerGas") ?? mf
        } else if let gp = try field("gasPrice") {
            maxFee = gp
            tip = gp
        } else {
            let t = try await RPC.quantity(chain, "eth_maxPriorityFeePerGas", [])
            guard let block = try await RPC.call(chain, "eth_getBlockByNumber", ["latest", false]) as? [String: Any],
                  let bfHex = block["baseFeePerGas"] as? String, let base = EthCodec.uint64(bfHex) else {
                throw ProviderError.internalError("couldn't read the base fee")
            }
            let (twice, o1) = base.multipliedReportingOverflow(by: 2)
            let (sum, o2) = twice.addingReportingOverflow(t)
            guard !o1, !o2 else { throw ProviderError.internalError("fee too large") }
            tip = EthCodec.minimal(t)
            maxFee = EthCodec.minimal(sum)
        }

        let unsigned = EthCodec.eip1559(chainId: chain.id, nonce: nonce, tip: tip, maxFee: maxFee, gas: gas,
                                        to: to, value: value, data: data)
        let sig = try await withLedger("Review the transaction on your Ledger") {
            try await self.ledger.signTypedTransaction(unsigned)
        }
        guard sig.v <= 1 else { throw ProviderError.internalError("unexpected y-parity \(sig.v)") }
        let signed = EthCodec.eip1559(chainId: chain.id, nonce: nonce, tip: tip, maxFee: maxFee, gas: gas,
                                      to: to, value: value, data: data, signature: (sig.v, sig.r, sig.s))
        let raw = "0x" + EthCodec.hex(signed).lowercased()
        guard let hash = try await RPC.call(chain, "eth_sendRawTransaction", [raw]) as? String else {
            throw ProviderError.internalError("node didn't return a transaction hash")
        }
        return hash
    }

    private func personalSign(_ params: [Any]) async throws -> String {
        guard let account, params.count >= 1, var msg = params[0] as? String else {
            throw ProviderError.invalidParams("personal_sign needs [message, address]")
        }
        // Some dApps send [address, message].
        if params.count >= 2, let second = params[1] as? String,
           msg.lowercased() == account.lowercased(), second.lowercased() != account.lowercased() {
            msg = second
        }
        let bytes: [UInt8]
        if msg.hasPrefix("0x"), let b = EthCodec.dataBytes(msg) {
            bytes = b
        } else {
            bytes = Array(msg.utf8)
        }
        let sig = try await withLedger("Review the message on your Ledger") {
            try await self.ledger.signPersonalMessage(bytes)
        }
        return "0x" + EthCodec.hex(sig.r + sig.s + [sig.v]).lowercased()
    }

    /// eth_signTypedData_v4 / v3: params are [address, typedData], typedData as a JSON string or object.
    /// v3 has no arrays of structs, which v4 encodes the same way, so one path serves both.
    private func signTypedData(_ params: [Any], on chain: Chain) async throws -> String {
        guard let account, params.count >= 2 else {
            throw ProviderError.invalidParams("eth_signTypedData_v4 needs [address, typedData]")
        }
        // Some dApps send [typedData, address].
        let (addr, raw) = params[0] is String && (params[0] as! String).hasPrefix("0x") && (params[0] as! String).count == 42
            ? (params[0], params[1]) : (params[1], params[0])
        guard let a = addr as? String, a.lowercased() == account.lowercased() else {
            throw ProviderError.invalidParams("typed data is for another account")
        }
        var typed: [String: Any]
        if let s = raw as? String, let d = s.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
            typed = obj
        } else if let obj = raw as? [String: Any] {
            typed = obj
        } else {
            throw ProviderError.invalidParams("typed data isn't JSON")
        }
        // A message for another chain would be signed for that chain: refuse it, as wallets do.
        if let domain = typed["domain"] as? [String: Any], let cid = domain["chainId"] {
            let id: UInt64? = (cid as? NSNumber)?.uint64Value
                ?? (cid as? String).flatMap { $0.hasPrefix("0x") ? UInt64($0.dropFirst(2), radix: 16) : UInt64($0) }
            if let id, id != chain.id {
                throw ProviderError.invalidParams("typed data is for chain \(id), but the wallet is on \(chain.id)")
            }
        }
        typed = EIP712.withDomainType(typed)
        let message = typed
        let sig = try await withLedger("Review the message on your Ledger") {
            try await self.ledger.signTypedData(message)
        }
        return "0x" + EthCodec.hex(sig.r + sig.s + [sig.v]).lowercased()
    }

    // MARK: Ledger status

    func cancelLedgerWait() { ledgerWaitCancelled = true }

    /// Waits until the Ledger answers (plugged in, unlocked, Ethereum app open), checking every second.
    /// Shows a card while waiting; Cancel rejects the site's request.
    private func waitForLedger() async throws {
        ledgerWaitCancelled = false
        defer { ledgerWait = nil }
        while true {
            do {
                _ = try await ledger.address()
                return
            } catch let e as LedgerError where e.isNotReady {
                ledgerWait = e.localizedDescription
            } catch let e as LedgerError {
                throw ProviderError.internalError(e.localizedDescription)
            } catch {
                // CryptoTokenKit errors here mean the connection isn't usable yet (e.g. just plugged in).
                ledgerWait = LedgerError.noCard.localizedDescription
            }
            for _ in 0..<10 {
                if ledgerWaitCancelled { throw ProviderError.rejected("Cancelled while waiting for the Ledger.") }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
    }

    private func withLedger<T>(_ task: String, _ work: @escaping () async throws -> T) async throws -> T {
        try await waitForLedger()
        ledgerTask = task
        ledgerTaskStart = Date()
        defer { ledgerTask = nil; ledgerTaskStart = nil }
        do {
            return try await work()
        } catch let e as LedgerError {
            if e.userRejected { throw ProviderError.rejected(e.localizedDescription) }
            throw ProviderError.internalError(e.localizedDescription)
        }
    }
}

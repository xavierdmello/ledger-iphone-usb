// WalletConnect wallet side: dApps anywhere (Safari, desktop) pair with this app, and requests go to the Ledger.

import Combine
import Foundation
import Security
import ReownWalletKit
import WalletConnectNetworking

@MainActor
final class WalletConnectService: ObservableObject {
    static let projectId = "e0b1a66097615ea733b7e04190fa2e91"

    @Published private(set) var sessions: [Session] = []
    @Published var proposal: Session.Proposal?
    @Published var lastError: String?
    @Published private(set) var isPairing = false

    private let wallet: WalletModel
    private var cancellables = Set<AnyCancellable>()
    private var configured = false

    private static let methods = ["eth_sendTransaction", "personal_sign", "eth_accounts", "eth_requestAccounts",
                                  "eth_chainId", "wallet_switchEthereumChain", "wallet_addEthereumChain"]
    private static let events = ["chainChanged", "accountsChanged"]

    init(wallet: WalletModel) {
        self.wallet = wallet
    }

    /// The app's default keychain access group ("TEAMID.bundle.id"), found by writing and reading back a probe item.
    private static func defaultKeychainAccessGroup() -> String? {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                    kSecAttrAccount as String: "accessGroupProbe",
                                    kSecAttrService as String: "ledgerusb",
                                    kSecReturnAttributes as String: true]
        var result: CFTypeRef?
        var status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { status = SecItemAdd(query as CFDictionary, &result) }
        guard status == errSecSuccess, let attrs = result as? [String: Any] else { return nil }
        return attrs[kSecAttrAccessGroup as String] as? String
    }

    func start() {
        guard !configured else { return }
        configured = true
        // The group identifier doubles as a keychain access group, so it must be one the app already owns
        // (team prefix + bundle id); a free developer account can't add App Groups. SideStore re-signs the app
        // with each user's own team, so read the prefix at runtime instead of hard-coding ours.
        let group = Self.defaultKeychainAccessGroup()
            ?? "Z93LAQCBJR." + (Bundle.main.bundleIdentifier ?? "com.xavierdmello.ledgerusb")
        Networking.configure(groupIdentifier: group, projectId: Self.projectId, socketFactory: URLSessionSocketFactory())
        let redirect = try? AppMetadata.Redirect(native: "ledgerusb://", universal: nil)
        let metadata = AppMetadata(name: "Ledger USB", description: "A USB Ledger on iPhone, over a cable",
                                   url: "https://github.com/xavierdmello/ledger-iphone-usb",
                                   icons: ["https://avatars.githubusercontent.com/u/37784886"],
                                   redirect: redirect ?? (try! AppMetadata.Redirect(native: "ledgerusb://", universal: nil)))
        WalletKit.configure(metadata: metadata, crypto: KeccakCryptoProvider())

        WalletKit.instance.sessionProposalPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] proposal, _ in self?.proposal = proposal }
            .store(in: &cancellables)
        WalletKit.instance.sessionRequestPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] request, _ in Task { await self?.handle(request) } }
            .store(in: &cancellables)
        WalletKit.instance.sessionsPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] sessions in self?.sessions = sessions }
            .store(in: &cancellables)
        sessions = WalletKit.instance.getSessions()
        for s in sessions { wallet.authorize(origin: Self.origin(s.peer)) }
    }

    func pair(_ text: String) {
        start()
        let uriString = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let uri = try? WalletConnectURI(uriString: uriString) else {
            lastError = "That isn't a WalletConnect link (it should start with wc:)."
            return
        }
        isPairing = true
        Task {
            defer { isPairing = false }
            do { try await WalletKit.instance.pair(uri: uri) } catch { lastError = error.localizedDescription }
        }
    }

    func approve(_ proposal: Session.Proposal) async {
        do {
            let account: String
            if let a = wallet.account { account = a } else { account = try await wallet.connectWallet() }
            var chainIds = Set(wallet.chains.map(\.id))
            for ns in proposal.requiredNamespaces.values.compactMap(\.chains) + (proposal.optionalNamespaces ?? [:]).values.compactMap(\.chains) {
                for c in ns where c.namespace == "eip155" { if let id = UInt64(c.reference) { chainIds.insert(id) } }
            }
            let chains = chainIds.compactMap { Blockchain("eip155:\($0)") }
            let accounts = chains.compactMap { Account(blockchain: $0, address: account) }
            let namespaces = try AutoNamespaces.build(sessionProposal: proposal, chains: chains,
                                                      methods: Self.methods, events: Self.events, accounts: accounts)
            _ = try await WalletKit.instance.approve(proposalId: proposal.id, namespaces: namespaces)
            wallet.authorize(origin: Self.origin(proposal.proposer))
            self.proposal = nil
        } catch {
            lastError = error.localizedDescription
            try? await WalletKit.instance.rejectSession(proposalId: proposal.id, reason: .userRejected)
            self.proposal = nil
        }
    }

    func reject(_ proposal: Session.Proposal) async {
        try? await WalletKit.instance.rejectSession(proposalId: proposal.id, reason: .userRejected)
        self.proposal = nil
    }

    func disconnect(_ session: Session) async {
        try? await WalletKit.instance.disconnect(topic: session.topic)
        wallet.revoke(origin: Self.origin(session.peer))
    }

    private func handle(_ request: Request) async {
        let origin = sessions.first { $0.topic == request.topic }.map { Self.origin($0.peer) } ?? "walletconnect"
        let result: RPCResult
        do {
            guard let id = UInt64(request.chainId.reference),
                  let chain = wallet.chains.first(where: { $0.id == id }) else {
                throw ProviderError.unknownChain(request.chainId.absoluteString)
            }
            let data = try JSONEncoder().encode(request.params)
            let params = (try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) as? [Any]) ?? []
            let value = try await wallet.handle(method: request.method, params: params, origin: origin, chainOverride: chain)
            result = .response(AnyCodable(any: value))
        } catch let e as ProviderError {
            result = .error(JSONRPCError(code: e.code, message: e.message))
        } catch {
            result = .error(JSONRPCError(code: -32603, message: error.localizedDescription))
        }
        do {
            try await WalletKit.instance.respond(topic: request.topic, requestId: request.id, response: result)
        } catch {
            lastError = error.localizedDescription
        }
    }

    static func origin(_ peer: AppMetadata) -> String { "wc:" + peer.url }
}

/// WalletConnect needs keccak256; recoverPubKey is only used for one-click auth, which this wallet doesn't offer.
struct KeccakCryptoProvider: CryptoProvider {
    struct Unsupported: Error {}
    func recoverPubKey(signature: EthereumSignature, message: Data) throws -> Data { throw Unsupported() }
    func keccak256(_ data: Data) -> Data { Data(Keccak.hash256([UInt8](data))) }
}

/// WalletConnect's relay socket on top of URLSessionWebSocketTask, so no third-party socket library is needed.
struct URLSessionSocketFactory: WebSocketFactory {
    func create(with url: URL) -> WebSocketConnecting { URLSessionSocket(request: URLRequest(url: url)) }
}

final class URLSessionSocket: NSObject, WebSocketConnecting, URLSessionWebSocketDelegate {
    var isConnected = false
    var onConnect: (() -> Void)?
    var onDisconnect: ((Error?) -> Void)?
    var onText: ((String) -> Void)?
    var request: URLRequest
    private var task: URLSessionWebSocketTask?
    private lazy var session = URLSession(configuration: .default, delegate: self, delegateQueue: OperationQueue())

    init(request: URLRequest) { self.request = request }

    func connect() {
        task?.cancel()
        let t = session.webSocketTask(with: request)
        task = t
        t.resume()
        receive(on: t)
    }

    func disconnect() {
        task?.cancel(with: .normalClosure, reason: nil)
    }

    func write(string: String, completion: (() -> Void)?) {
        task?.send(.string(string)) { _ in completion?() }
    }

    private func receive(on t: URLSessionWebSocketTask) {
        t.receive { [weak self] result in
            guard let self, t === self.task else { return }
            switch result {
            case .success(.string(let text)):
                self.onText?(text)
                self.receive(on: t)
            case .success(.data(let data)):
                if let text = String(data: data, encoding: .utf8) { self.onText?(text) }
                self.receive(on: t)
            case .success:
                self.receive(on: t)
            case .failure(let error):
                if self.isConnected {
                    self.isConnected = false
                    self.onDisconnect?(error)
                }
            }
        }
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol protocol: String?) {
        guard webSocketTask === task else { return }
        isConnected = true
        onConnect?()
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        guard webSocketTask === task else { return }
        isConnected = false
        onDisconnect?(nil)
    }
}

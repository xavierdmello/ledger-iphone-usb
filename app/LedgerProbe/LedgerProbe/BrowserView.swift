// A minimal dApp browser: WKWebView + the injected Ledger USB provider + native approvals.

import SwiftUI
import WebKit

@MainActor
final class BrowserController: NSObject, ObservableObject {
    @Published var addressText = ""
    @Published private(set) var title = ""
    @Published private(set) var canGoBack = false
    @Published private(set) var canGoForward = false
    @Published private(set) var isLoading = false
    /// A window opened by the page (window.open / target=_blank). Shown as a sheet so window.opener keeps working.
    @Published var popup: WKWebView?
    @Published var jsDialog: JSDialog?
    @Published private(set) var metaMaskCompat = UserDefaults.standard.bool(forKey: "metaMaskCompat")

    struct JSDialog: Identifiable {
        let id = UUID()
        let message: String
        let isConfirm: Bool
        let done: (Bool) -> Void
    }

    let webView: WKWebView
    let wallet: WalletModel
    private var observations: [NSKeyValueObservation] = []

    /// The first entry is the start page.
    static let bookmarks: [(String, String)] = [
        ("Zerion", "https://app.zerion.io"),
        ("DeBank", "https://debank.com"),
        ("Zapper", "https://zapper.xyz"),
        ("MetaMask Portfolio", "https://portfolio.metamask.io"),
        ("Uniswap", "https://app.uniswap.org"),
        ("MetaMask test dApp", "https://metamask.github.io/test-dapp/"),
        ("Etherscan", "https://etherscan.io"),
    ]

    init(wallet: WalletModel) {
        self.wallet = wallet
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        // Look like Safari: some sites treat unknown in-app browsers differently.
        config.applicationNameForUserAgent = "Version/26.0 Mobile/15E148 Safari/604.1"
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        let controller = WKUserContentController()
        config.userContentController = controller
        webView = WKWebView(frame: .zero, configuration: config)
        webView.allowsBackForwardNavigationGestures = true
        if #available(iOS 16.4, *) { webView.isInspectable = true }  // Safari > Develop on the Mac can inspect pages
        super.init()
        installScripts()

        controller.addScriptMessageHandler(BridgeHandler(owner: self), contentWorld: .page, name: ProviderScript.handlerName)
        controller.add(DebugLog.Handler(), contentWorld: .page, name: DebugLog.handlerName)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        observations = [
            webView.observe(\.url) { [weak self] wv, _ in
                Task { @MainActor in self?.addressText = wv.url?.absoluteString ?? "" }
            },
            webView.observe(\.title) { [weak self] wv, _ in
                Task { @MainActor in self?.title = wv.title ?? "" }
            },
            webView.observe(\.canGoBack) { [weak self] wv, _ in
                Task { @MainActor in self?.canGoBack = wv.canGoBack }
            },
            webView.observe(\.canGoForward) { [weak self] wv, _ in
                Task { @MainActor in self?.canGoForward = wv.canGoForward }
            },
            webView.observe(\.isLoading) { [weak self] wv, _ in
                Task { @MainActor in self?.isLoading = wv.isLoading }
            },
        ]
        wallet.emit = { [weak self] event, value in self?.emit(event, value) }
        load(Self.bookmarks[0].1)
    }

    private func installScripts() {
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        if metaMaskCompat {
            // MetaMask's SDK only uses the in-page provider inside "MetaMask's in-app browser": it checks for
            // window.ReactNativeWebView and a user agent ending in "MetaMaskMobile". Otherwise it waits on the MetaMask app.
            controller.addUserScript(WKUserScript(source: """
                window.__ledgerUsbCompat = true;
                if (!window.ReactNativeWebView) {
                  window.ReactNativeWebView = { postMessage: function (m) {
                    try { window.webkit.messageHandlers.ledgerUsbLog.postMessage("RNWV.postMessage " + String(m).slice(0, 380)); } catch (e) {}
                  } };
                }
                """, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        }
        applyUserAgent()
        controller.addUserScript(WKUserScript(source: ProviderScript.source,
                                              injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        controller.addUserScript(WKUserScript(source: DebugLog.consoleScript,
                                              injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .page))
        wallet.metaMaskCompat = metaMaskCompat
    }

    private func applyUserAgent() {
        guard metaMaskCompat else { webView.customUserAgent = nil; return }
        webView.customUserAgent = nil
        webView.evaluateJavaScript("navigator.userAgent") { [weak self] result, _ in
            guard let self, self.metaMaskCompat, let ua = result as? String else { return }
            self.webView.customUserAgent = ua.hasSuffix("MetaMaskMobile") ? ua : ua + " MetaMaskMobile"
            self.webView.reload()
        }
    }

    func setMetaMaskCompat(_ on: Bool) {
        metaMaskCompat = on
        UserDefaults.standard.set(on, forKey: "metaMaskCompat")
        installScripts()
        if !on { webView.reload() }  // when on, applyUserAgent reloads once the user agent is set
    }

    func load(_ text: String) {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return }
        if !s.contains("://") {
            s = s.contains(".") && !s.contains(" ")
                ? "https://" + s
                : "https://www.google.com/search?q=" + (s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? s)
        }
        guard let url = URL(string: s) else { return }
        webView.load(URLRequest(url: url))
    }

    private func emit(_ event: String, _ value: Any) {
        guard let e = Self.json(event), let v = Self.json(value) else { return }
        webView.evaluateJavaScript("window.__ledgerUsbEmit && window.__ledgerUsbEmit(\(e), \(v))", in: nil, in: .page)
    }

    private static func json(_ value: Any) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed]) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    fileprivate func handle(_ message: WKScriptMessage) async -> Any {
        guard message.frameInfo.isMainFrame else {
            return ["error": ["code": 4100, "message": "Requests from embedded frames aren't allowed."]]
        }
        let origin = message.frameInfo.securityOrigin
        let originString = origin.port == 0 ? "\(origin.protocol)://\(origin.host)" : "\(origin.protocol)://\(origin.host):\(origin.port)"
        guard let body = message.body as? [String: Any], let method = body["method"] as? String else {
            return ["error": ["code": -32600, "message": "Invalid request"]]
        }
        let params = body["params"] as? [Any] ?? []
        do {
            let result = try await wallet.handle(method: method, params: params, origin: originString)
            DebugLog.write("rpc \(originString) \(method) -> ok \(String(describing: result).prefix(160))")
            return ["result": result]
        } catch let e as ProviderError {
            DebugLog.write("rpc \(originString) \(method) -> error \(e.code) \(e.message)")
            return ["error": ["code": e.code, "message": e.message]]
        } catch {
            DebugLog.write("rpc \(originString) \(method) -> error \(error.localizedDescription)")
            return ["error": ["code": -32603, "message": error.localizedDescription]]
        }
    }
}

/// Separate object so the user content controller doesn't retain the controller.
private final class BridgeHandler: NSObject, WKScriptMessageHandlerWithReply {
    weak var owner: BrowserController?
    init(owner: BrowserController) { self.owner = owner }

    @MainActor
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage,
                               replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
        guard let owner else { replyHandler(nil, "browser closed"); return }
        Task { @MainActor in
            replyHandler(await owner.handle(message), nil)
        }
    }
}

extension BrowserController: WKNavigationDelegate, WKUIDelegate {
    /// Real popups: the new view must use the given configuration so window.opener and postMessage work
    /// (Coinbase's keys.coinbase.com, sign-in windows, wallet SDK popups).
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        DebugLog.write("popup \(navigationAction.request.url?.absoluteString ?? "?")")
        let child = WKWebView(frame: .zero, configuration: configuration)
        if #available(iOS 16.4, *) { child.isInspectable = true }
        child.uiDelegate = self
        child.navigationDelegate = self
        popup = child
        return child
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        DebugLog.write("nav \(webView === self.webView ? "main" : "popup") \(webView.url?.absoluteString ?? "?")")
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        // Deep links (metamask://, wc:, etc.) would otherwise fail silently; log them and let iOS open them.
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "data", "blob", "javascript"].contains(scheme) {
            DebugLog.write("external link \(url.absoluteString.prefix(200))")
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webViewDidClose(_ webView: WKWebView) {
        if webView === popup { popup = nil }
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        jsDialog = JSDialog(message: message, isConfirm: false) { _ in completionHandler() }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        jsDialog = JSDialog(message: message, isConfirm: true, done: completionHandler)
    }
}

struct BrowserView: View {
    @StateObject private var wallet: WalletModel
    @StateObject private var browser: BrowserController
    @FocusState private var addressFocused: Bool

    init() {
        let w = WalletModel()
        _wallet = StateObject(wrappedValue: w)
        _browser = StateObject(wrappedValue: BrowserController(wallet: w))
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            if browser.isLoading { ProgressView().progressViewStyle(.linear) }
            WebViewHost(webView: browser.webView)
        }
        .overlay(alignment: .bottom) { ledgerBanner }
        .alert(item: $wallet.approval) { req in
            Alert(title: Text(req.title), message: Text(req.message),
                  primaryButton: .default(Text(req.confirm)) { req.decide(true) },
                  secondaryButton: .cancel { req.decide(false) })
        }
        .sheet(isPresented: Binding(get: { browser.popup != nil }, set: { if !$0 { browser.popup = nil } })) {
            if let popup = browser.popup {
                NavigationStack {
                    WebViewHost(webView: popup)
                        .ignoresSafeArea(edges: .bottom)
                        .navigationTitle(popup.url?.host ?? "")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Close") { browser.popup = nil }
                            }
                        }
                }
            }
        }
        .background(
            Color.clear.alert(item: $browser.jsDialog) { d in
                d.isConfirm
                    ? Alert(title: Text(d.message), primaryButton: .default(Text("OK")) { d.done(true) },
                            secondaryButton: .cancel { d.done(false) })
                    : Alert(title: Text(d.message), dismissButton: .default(Text("OK")) { d.done(true) })
            }
        )
    }

    private var toolbar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                TextField("Search or enter address", text: $browser.addressText)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.webSearch)
                    .submitLabel(.go)
                    .focused($addressFocused)
                    .onSubmit { browser.load(browser.addressText) }
                Menu {
                    ForEach(BrowserController.bookmarks, id: \.1) { b in
                        Button(b.0) { browser.load(b.1) }
                    }
                } label: { Image(systemName: "book") }
            }
            HStack(spacing: 16) {
                Button { browser.webView.goBack() } label: { Image(systemName: "chevron.left") }
                    .disabled(!browser.canGoBack)
                Button { browser.webView.goForward() } label: { Image(systemName: "chevron.right") }
                    .disabled(!browser.canGoForward)
                Button { browser.webView.reload() } label: { Image(systemName: "arrow.clockwise") }
                Spacer()
                Menu {
                    ForEach(wallet.chains) { c in
                        Button { wallet.switchChain(to: c) } label: {
                            if c == wallet.chain { Label(c.name, systemImage: "checkmark") } else { Text(c.name) }
                        }
                    }
                } label: {
                    Label(wallet.chain.name, systemImage: "network").font(.footnote)
                }
                Menu {
                    if let a = wallet.account {
                        Button("Copy address") { UIPasteboard.general.string = a }
                    }
                    Toggle("MetaMask compatibility", isOn: Binding(get: { browser.metaMaskCompat },
                                                                    set: { browser.setMetaMaskCompat($0) }))
                    Button("Disconnect all sites", role: .destructive) { wallet.disconnectAll() }
                } label: {
                    Text(wallet.account.map { "\($0.prefix(6))…\($0.suffix(4))" } ?? "Not connected")
                        .font(.footnote.monospaced())
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    @ViewBuilder private var ledgerBanner: some View {
        if let task = wallet.ledgerTask {
            TimelineView(.periodic(from: .now, by: 0.5)) { tl in
                HStack(spacing: 10) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task).font(.subheadline.bold())
                        if let start = wallet.ledgerTaskStart {
                            Text(String(format: "Waiting %.0f s · keep the Ethereum app open", tl.date.timeIntervalSince(start)))
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                .padding(12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                .padding()
            }
        }
    }
}

private struct WebViewHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

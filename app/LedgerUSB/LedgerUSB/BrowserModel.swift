// Tabs, web views and their delegates. Every tab shares one WalletModel (one Ledger, one set of connected sites).

import SwiftUI
import WebKit

@MainActor
final class BrowserTab: ObservableObject, Identifiable {
    let id: UUID
    /// nil means the tab shows the home screen.
    @Published var url: URL?
    @Published var title = ""
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var snapshot: UIImage?
    fileprivate(set) var webView: WKWebView?
    fileprivate var observations: [NSKeyValueObservation] = []

    init(id: UUID = UUID(), url: URL? = nil, title: String = "") {
        self.id = id
        self.url = url
        self.title = title
    }

    var displayTitle: String {
        if url == nil { return "Home" }
        return title.isEmpty ? (url?.host ?? "Page") : title
    }
}

@MainActor
final class BrowserModel: NSObject, ObservableObject {
    @Published private(set) var tabs: [BrowserTab] = []
    @Published var currentID: UUID
    @Published var popup: WKWebView?
    @Published var jsDialog: JSDialog?
    @Published private(set) var metaMaskCompat = UserDefaults.standard.bool(forKey: "metaMaskCompat")

    struct JSDialog: Identifiable {
        let id = UUID()
        let message: String
        let isConfirm: Bool
        let done: (Bool) -> Void
    }

    let wallet: WalletModel
    /// Called with wc: links clicked in pages, so WalletConnect can pair.
    var onWalletConnectURI: ((String) -> Void)?
    private let processPool = WKProcessPool()
    private static let tabsKey = "browserTabs"

    var current: BrowserTab { tabs.first { $0.id == currentID } ?? tabs[0] }

    init(wallet: WalletModel) {
        self.wallet = wallet
        let restored = Self.loadTabs()
        let initial = restored.isEmpty ? [BrowserTab()] : restored
        currentID = (UserDefaults.standard.string(forKey: "browserCurrentTab").flatMap(UUID.init(uuidString:)))
            .flatMap { id in initial.contains { $0.id == id } ? id : nil } ?? initial[0].id
        super.init()
        tabs = initial
        wallet.metaMaskCompat = metaMaskCompat
        wallet.emit = { [weak self] event, value in self?.broadcast(event, value) }
        if let url = current.url { open(url, in: current) }
    }

    // MARK: tabs

    func newTab() {
        let tab = BrowserTab()
        tabs.append(tab)
        select(tab)
    }

    func select(_ tab: BrowserTab) {
        currentID = tab.id
        if let url = tab.url, tab.webView == nil { open(url, in: tab) }
        save()
    }

    func close(_ tab: BrowserTab) {
        tab.webView?.stopLoading()
        tabs.removeAll { $0.id == tab.id }
        if tabs.isEmpty { tabs = [BrowserTab()] }
        if !tabs.contains(where: { $0.id == currentID }) { currentID = tabs[tabs.count - 1].id }
        save()
    }

    func closeAll() {
        tabs.forEach { $0.webView?.stopLoading() }
        tabs = [BrowserTab()]
        currentID = tabs[0].id
        save()
    }

    func goHome() {
        let tab = current
        tab.webView?.stopLoading()
        tab.url = nil
        tab.title = ""
        save()
    }

    /// Typed text: an address, or a Google search.
    func load(_ text: String) {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return }
        if !s.contains("://") {
            s = s.contains(".") && !s.contains(" ")
                ? "https://" + s
                : "https://www.google.com/search?q=" + (s.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? s)
        }
        guard let url = URL(string: s) else { return }
        open(url, in: current)
    }

    func open(_ url: URL, in tab: BrowserTab) {
        let web = tab.webView ?? makeWebView(for: tab)
        tab.url = url
        web.load(URLRequest(url: url))
        save()
    }

    func captureSnapshot() {
        guard let web = current.webView, current.url != nil else { return }
        let tab = current
        web.takeSnapshot(with: nil) { image, _ in
            Task { @MainActor in tab.snapshot = image }
        }
    }

    // MARK: MetaMask compatibility

    func setMetaMaskCompat(_ on: Bool) {
        metaMaskCompat = on
        UserDefaults.standard.set(on, forKey: "metaMaskCompat")
        wallet.metaMaskCompat = on
        for tab in tabs {
            guard let web = tab.webView else { continue }
            installScripts(on: web)
            applyUserAgent(web, reload: true)
        }
    }

    // MARK: web views

    private func makeWebView(for tab: BrowserTab) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.processPool = processPool
        config.allowsInlineMediaPlayback = true
        // Look like Safari: some sites treat unknown in-app browsers differently.
        config.applicationNameForUserAgent = "Version/26.0 Mobile/15E148 Safari/604.1"
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.userContentController = WKUserContentController()
        let web = WKWebView(frame: .zero, configuration: config)
        web.allowsBackForwardNavigationGestures = true
        if #available(iOS 16.4, *) { web.isInspectable = true }  // Safari > Develop on the Mac can inspect pages
        installScripts(on: web)
        config.userContentController.addScriptMessageHandler(BridgeHandler(owner: self), contentWorld: .page,
                                                             name: ProviderScript.handlerName)
        config.userContentController.add(DebugLog.Handler(), contentWorld: .page, name: DebugLog.handlerName)
        web.navigationDelegate = self
        web.uiDelegate = self
        tab.webView = web
        tab.observations = [
            web.observe(\.url) { [weak tab] wv, _ in Task { @MainActor in if let u = wv.url { tab?.url = u } } },
            web.observe(\.title) { [weak tab] wv, _ in Task { @MainActor in tab?.title = wv.title ?? "" } },
            web.observe(\.canGoBack) { [weak tab] wv, _ in Task { @MainActor in tab?.canGoBack = wv.canGoBack } },
            web.observe(\.canGoForward) { [weak tab] wv, _ in Task { @MainActor in tab?.canGoForward = wv.canGoForward } },
            web.observe(\.isLoading) { [weak self, weak tab] wv, _ in
                Task { @MainActor in
                    tab?.isLoading = wv.isLoading
                    if !wv.isLoading { self?.save() }
                }
            },
        ]
        applyUserAgent(web, reload: false)
        return web
    }

    private func installScripts(on web: WKWebView) {
        let controller = web.configuration.userContentController
        controller.removeAllUserScripts()
        if metaMaskCompat {
            // MetaMask's SDK only uses the page wallet inside "MetaMask's in-app browser": it checks for
            // window.ReactNativeWebView and a user agent ending in "MetaMaskMobile".
            controller.addUserScript(WKUserScript(source: """
                window.__ledgerUsbCompat = true;
                if (!window.ReactNativeWebView) { window.ReactNativeWebView = { postMessage: function () {} }; }
                """, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        }
        controller.addUserScript(WKUserScript(source: ProviderScript.source,
                                              injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
        controller.addUserScript(WKUserScript(source: DebugLog.consoleScript,
                                              injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .page))
    }

    private func applyUserAgent(_ web: WKWebView, reload: Bool) {
        web.customUserAgent = nil
        guard metaMaskCompat else { if reload { web.reload() }; return }
        web.evaluateJavaScript("navigator.userAgent") { [weak self] result, _ in
            guard let self, self.metaMaskCompat, let ua = result as? String else { return }
            web.customUserAgent = ua.hasSuffix("MetaMaskMobile") ? ua : ua + " MetaMaskMobile"
            if reload { web.reload() }
        }
    }

    private func broadcast(_ event: String, _ value: Any) {
        guard let e = Self.json(event), let v = Self.json(value) else { return }
        for web in tabs.compactMap(\.webView) + [popup].compactMap({ $0 }) {
            web.evaluateJavaScript("window.__ledgerUsbEmit && window.__ledgerUsbEmit(\(e), \(v))", in: nil, in: .page)
        }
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

    // MARK: persistence

    private struct SavedTab: Codable { let id: UUID; let url: URL?; let title: String }

    private func save() {
        let saved = tabs.map { SavedTab(id: $0.id, url: $0.url, title: $0.title) }
        if let data = try? JSONEncoder().encode(saved) { UserDefaults.standard.set(data, forKey: Self.tabsKey) }
        UserDefaults.standard.set(currentID.uuidString, forKey: "browserCurrentTab")
    }

    private static func loadTabs() -> [BrowserTab] {
        guard let data = UserDefaults.standard.data(forKey: tabsKey),
              let saved = try? JSONDecoder().decode([SavedTab].self, from: data) else { return [] }
        return saved.map { BrowserTab(id: $0.id, url: $0.url, title: $0.title) }
    }
}

/// Separate object so the user content controller doesn't retain the model.
private final class BridgeHandler: NSObject, WKScriptMessageHandlerWithReply {
    weak var owner: BrowserModel?
    init(owner: BrowserModel) { self.owner = owner }

    @MainActor
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage,
                               replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
        guard let owner else { replyHandler(nil, "browser closed"); return }
        Task { @MainActor in replyHandler(await owner.handle(message), nil) }
    }
}

extension BrowserModel: WKNavigationDelegate, WKUIDelegate {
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
        DebugLog.write("nav \(webView === popup ? "popup" : "tab") \(webView.url?.absoluteString ?? "?")")
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "data", "blob", "javascript"].contains(scheme) {
            DebugLog.write("external link \(url.absoluteString.prefix(200))")
            if scheme == "wc" {
                // A dApp's "WalletConnect" link: pair with our own wallet instead of handing it to iOS.
                onWalletConnectURI?(url.absoluteString)
            } else {
                UIApplication.shared.open(url)
            }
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

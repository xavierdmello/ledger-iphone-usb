// The app's one screen: a tabbed dApp browser with a Safari-style bottom toolbar.

import ReownWalletKit
import SwiftUI
import WebKit

struct BrowserView: View {
    @StateObject private var wallet: WalletModel
    @StateObject private var browser: BrowserModel
    @StateObject private var tiles = TileStore()
    @StateObject private var portfolio = PortfolioModel()
    @StateObject private var walletConnect: WalletConnectService
    @State private var showTabs = false
    @State private var showWalletConnect = false
    @State private var editingAddress = false
    @State private var addressText = ""
    @FocusState private var addressFocused: Bool

    init() {
        let w = WalletModel()
        let b = BrowserModel(wallet: w)
        let wc = WalletConnectService(wallet: w)
        b.onWalletConnectURI = { [weak wc] uri in wc?.pair(uri) }
        _wallet = StateObject(wrappedValue: w)
        _browser = StateObject(wrappedValue: b)
        _walletConnect = StateObject(wrappedValue: wc)
    }

    var body: some View {
        VStack(spacing: 0) {
            TabContent(tab: browser.current, browser: browser, wallet: wallet, tiles: tiles, portfolio: portfolio) {
                showWalletConnect = true
            }
            .id(browser.currentID)
            BottomBar(tab: browser.current, browser: browser, wallet: wallet,
                      editing: $editingAddress, addressText: $addressText, addressFocused: $addressFocused,
                      showTabs: $showTabs, showWalletConnect: $showWalletConnect)
        }
        .overlay(alignment: .bottom) { ledgerBanner.padding(.bottom, 56) }
        .overlay { ledgerWaitCard }
        .onAppear {
            // Resume WalletConnect sessions from earlier launches.
            if UserDefaults.standard.bool(forKey: "wcUsed") { walletConnect.start() }
        }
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
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { browser.popup = nil } } }
                }
            }
        }
        .sheet(isPresented: $showWalletConnect) {
            WalletConnectView(service: walletConnect)
                .onAppear { UserDefaults.standard.set(true, forKey: "wcUsed") }
        }
        .sheet(item: $walletConnect.proposal) { proposal in
            WalletConnectProposalView(service: walletConnect, proposal: proposal)
        }
        .fullScreenCover(isPresented: $showTabs) {
            TabSwitcher(browser: browser, isPresented: $showTabs)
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

    /// Shown when a site needs the Ledger but it isn't ready yet. Keeps checking until it is, or the user cancels.
    @ViewBuilder private var ledgerWaitCard: some View {
        if let message = wallet.ledgerWait {
            ZStack {
                Color.black.opacity(0.35).ignoresSafeArea()
                VStack(spacing: 14) {
                    Image(systemName: "cable.connector").font(.system(size: 34))
                    Text("Connect your Ledger").font(.headline)
                    Text(message).font(.subheadline).multilineTextAlignment(.center)
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Plug it into the iPhone", systemImage: "1.circle")
                        Label("Unlock it with your PIN", systemImage: "2.circle")
                        Label("Open the Ethereum app", systemImage: "3.circle")
                    }
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Waiting for the Ledger…").font(.footnote).foregroundColor(.secondary)
                    }
                    Button("Cancel", role: .cancel) { wallet.cancelLedgerWait() }
                        .buttonStyle(.bordered)
                }
                .padding(22)
                .frame(maxWidth: 320)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
            }
        }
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

extension Session.Proposal: @retroactive Identifiable {}

/// The current tab: the home screen, or its web page.
private struct TabContent: View {
    @ObservedObject var tab: BrowserTab
    let browser: BrowserModel
    let wallet: WalletModel
    let tiles: TileStore
    let portfolio: PortfolioModel
    let openWalletConnect: () -> Void

    var body: some View {
        if tab.url == nil {
            HomeView(browser: browser, wallet: wallet, tiles: tiles, portfolio: portfolio, openWalletConnect: openWalletConnect)
        } else if let web = tab.webView {
            VStack(spacing: 0) {
                if tab.isLoading { ProgressView().progressViewStyle(.linear) }
                WebViewHost(webView: web)
            }
        } else {
            Color(.systemBackground)
        }
    }
}

/// Safari-style bottom toolbar: back, forward, address, tabs, menu.
private struct BottomBar: View {
    @ObservedObject var tab: BrowserTab
    @ObservedObject var browser: BrowserModel
    @ObservedObject var wallet: WalletModel
    @Binding var editing: Bool
    @Binding var addressText: String
    var addressFocused: FocusState<Bool>.Binding
    @Binding var showTabs: Bool
    @Binding var showWalletConnect: Bool

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            if editing {
                HStack {
                    TextField("Search Google or enter address", text: $addressText)
                        .textFieldStyle(.roundedBorder)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.webSearch)
                        .submitLabel(.go)
                        .focused(addressFocused)
                        .onSubmit { browser.load(addressText); editing = false }
                    Button("Cancel") { editing = false }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            } else {
                HStack(spacing: 18) {
                    Button { tab.webView?.goBack() } label: { Image(systemName: "chevron.left") }
                        .disabled(!tab.canGoBack)
                    Button { tab.webView?.goForward() } label: { Image(systemName: "chevron.right") }
                        .disabled(!tab.canGoForward)
                    Button {
                        addressText = tab.url?.absoluteString ?? ""
                        editing = true
                        DispatchQueue.main.async { addressFocused.wrappedValue = true }
                    } label: {
                        HStack(spacing: 4) {
                            if tab.url?.scheme == "https" { Image(systemName: "lock.fill").font(.caption2) }
                            Text(tab.url?.host ?? "Search or enter address")
                                .lineLimit(1)
                                .font(.subheadline)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color(.secondarySystemBackground), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    Button {
                        browser.captureSnapshot()
                        showTabs = true
                    } label: {
                        Text("\(browser.tabs.count)")
                            .font(.footnote.bold())
                            .frame(width: 22, height: 22)
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(lineWidth: 1.5))
                    }
                    menu
                }
                .padding(.horizontal)
                .padding(.vertical, 10)
            }
        }
        .background(.bar)
    }

    private var menu: some View {
        Menu {
            Button { browser.goHome() } label: { Label("Home", systemImage: "house") }
            Button { tab.webView?.reload() } label: { Label("Reload", systemImage: "arrow.clockwise") }
                .disabled(tab.url == nil)
            if let url = tab.url {
                ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
                Button { UIPasteboard.general.url = url } label: { Label("Copy link", systemImage: "link") }
            }
            Divider()
            Menu {
                ForEach(wallet.chains) { c in
                    Button { wallet.switchChain(to: c) } label: {
                        if c == wallet.chain { Label(c.name, systemImage: "checkmark") } else { Text(c.name) }
                    }
                }
            } label: { Label("Network: \(wallet.chain.name)", systemImage: "network") }
            if let a = wallet.account {
                Button { UIPasteboard.general.string = a } label: {
                    Label("Copy \(a.prefix(6))…\(a.suffix(4))", systemImage: "doc.on.doc")
                }
            }
            Button { showWalletConnect = true } label: { Label("WalletConnect", systemImage: "qrcode.viewfinder") }
            Toggle("MetaMask compatibility", isOn: Binding(get: { browser.metaMaskCompat },
                                                            set: { browser.setMetaMaskCompat($0) }))
            Button("Disconnect all sites", role: .destructive) { wallet.disconnectAll() }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
    }
}

/// Grid of open tabs: tap to switch, ✕ to close, + for a new tab.
private struct TabSwitcher: View {
    @ObservedObject var browser: BrowserModel
    @Binding var isPresented: Bool
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(browser.tabs) { tab in
                        TabCard(tab: tab, isCurrent: tab.id == browser.currentID) {
                            browser.select(tab)
                            isPresented = false
                        } close: {
                            withAnimation { browser.close(tab) }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("\(browser.tabs.count) Tabs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close All", role: .destructive) { browser.closeAll(); isPresented = false }
                }
                ToolbarItem(placement: .bottomBar) {
                    Button { browser.newTab(); isPresented = false } label: { Image(systemName: "plus") }
                }
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { isPresented = false } }
            }
        }
    }
}

private struct TabCard: View {
    @ObservedObject var tab: BrowserTab
    let isCurrent: Bool
    let select: () -> Void
    let close: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let image = tab.snapshot {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Color(.secondarySystemBackground)
                            .overlay(Image(systemName: tab.url == nil ? "house" : "globe").font(.largeTitle).foregroundColor(.secondary))
                    }
                }
                .frame(height: 200)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(isCurrent ? Color.accentColor : .clear, lineWidth: 3))
                .onTapGesture(perform: select)
                Button(action: close) {
                    Image(systemName: "xmark.circle.fill").font(.title3).symbolRenderingMode(.hierarchical)
                }
                .padding(6)
            }
            Text(tab.displayTitle).font(.caption).lineLimit(1)
        }
    }
}

struct WebViewHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

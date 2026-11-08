import SwiftUI

@main
struct LedgerProbeApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                BrowserView()
                    .tabItem { Label("Browser", systemImage: "globe") }
                ContentView()
                    .tabItem { Label("Probe", systemImage: "wrench.and.screwdriver") }
            }
        }
    }
}

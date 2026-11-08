import SwiftUI

@main
struct LedgerProbeApp: App {
    var body: some Scene {
        // The browser is the whole app. ContentView (the old Probe screen) stays in the project for Ledger debugging.
        WindowGroup { BrowserView() }
    }
}

import SwiftUI

@main
struct LedgerUSBApp: App {
    var body: some Scene {
        // The browser is the whole app.
        WindowGroup { BrowserView() }
    }
}

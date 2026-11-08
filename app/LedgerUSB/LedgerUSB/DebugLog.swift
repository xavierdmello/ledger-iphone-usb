// Debug log: page console output, page errors, wallet requests and navigations, written to Documents/debug.log.
// Read it from the Simulator's app container, or from a device with `devicectl device copy from`.

import Foundation
import WebKit

enum DebugLog {
    static let handlerName = "ledgerUsbLog"

    static let url: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("debug.log")

    private static let queue = DispatchQueue(label: "debug-log")
    private static let formatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withTime, .withFractionalSeconds, .withColonSeparatorInTime]
        return f
    }()

    static func write(_ line: String) {
        let stamped = "\(formatter.string(from: Date())) \(line)\n"
        queue.async {
            guard let data = stamped.data(using: .utf8) else { return }
            if let h = try? FileHandle(forWritingTo: url) {
                h.seekToEndOfFile()
                h.write(data)
                try? h.close()
            } else {
                try? data.write(to: url)
            }
        }
    }

    final class Handler: NSObject, WKScriptMessageHandler {
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            let host = message.frameInfo.securityOrigin.host
            DebugLog.write("js \(host)\(message.frameInfo.isMainFrame ? "" : " (frame)") \(String(describing: message.body).prefix(400))")
        }
    }

    static let consoleScript = #"""
(() => {
  const h = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.ledgerUsbLog;
  if (!h || window.__ledgerUsbLogInstalled) return;
  window.__ledgerUsbLogInstalled = true;
  const fmt = (a) => { try { return typeof a === "string" ? a : (a instanceof Error ? a.stack || a.message : JSON.stringify(a)); } catch (e) { return String(a); } };
  for (const level of ["log", "info", "warn", "error", "debug"]) {
    const orig = console[level];
    console[level] = function (...args) {
      try { h.postMessage(level + ": " + args.map(fmt).join(" ").slice(0, 400)); } catch (e) {}
      return orig.apply(this, args);
    };
  }
  window.addEventListener("error", (e) => { try { h.postMessage("uncaught: " + (e.message || "") + " @ " + (e.filename || "") + ":" + (e.lineno || "")); } catch (x) {} });
  window.addEventListener("unhandledrejection", (e) => { try { h.postMessage("unhandled rejection: " + fmt(e.reason)); } catch (x) {} });
})();
"""#
}

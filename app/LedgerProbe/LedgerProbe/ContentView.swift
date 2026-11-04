// UNTESTED reference code (written without a compiler in the research session).
// Drop into a new SwiftUI iOS app (deployment target iOS 16+).
// Entitlements file: add <key>com.apple.security.smartcard</key><true/> (see docs/RESEARCH.md §2.1 — may or may not be required).
//
// Usage: open an app on the Ledger that exposes CCID (Phase 1: Ledger's OpenPGP app;
// Phase 2: ETH app rebuilt with ENABLE_USB_CCID = 1), plug into the iPhone, tap a button.

import SwiftUI
import CryptoTokenKit

struct ContentView: View {
    @State private var log = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button("1. List readers") { listReaders() }
            Button("2. Probe (SELECT OpenPGP + app version)") {
                Task { await send(["00A4040006D27600012401", "B0010000"]) }
            }
            Button("Button-wait test (OpenPGP): Confirm PIN, then choose No") {
                Task { await send(["00A4040006D27600012401", "EF20008100"]) }
            }
            Button("3. ETH address m/44'/60'/0'/0/0 (silent)") {
                Task { await send(["E002000015058000002C8000003C800000000000000000000000"]) }
            }
            Button("4. ETH address (confirm on device)") {
                Task { await send(["E002010015058000002C8000003C800000000000000000000000"]) }
            }
            Button("Clear") { log = "" }
            ScrollView {
                Text(log)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
    }

    private func say(_ s: String) { log += s + "\n" }

    private func listReaders() {
        guard let mgr = TKSmartCardSlotManager.default else {
            say("TKSmartCardSlotManager.default == nil (entitlement? unsupported?)")
            return
        }
        say("slots: \(mgr.slotNames)")
        for name in mgr.slotNames {
            // state raw values: 0 missing, 1 empty, 2 probing, 3 muteCard, 4 validCard
            let state = mgr.slotNamed(name)?.state.rawValue ?? -1
            say("  \(name) state=\(state)")
        }
    }

    private func send(_ apdus: [String]) async {
        guard let mgr = TKSmartCardSlotManager.default else { say("slot manager nil"); return }
        guard let name = mgr.slotNames.first else { say("no readers"); return }
        guard let slot = mgr.slotNamed(name) else { say("slot \(name) unavailable"); return }
        guard let card = slot.makeSmartCard() else { say("no card in slot \(name) (state=\(slot.state.rawValue))"); return }
        do {
            guard try await card.beginSession() else { say("beginSession refused"); return }
            defer { card.endSession() }
            for apdu in apdus {
                let start = Date()
                say("> \(apdu)")
                let resp: Data
                do {
                    resp = try await card.transmit(Data(hex: apdu))
                } catch {
                    let ms = Int(Date().timeIntervalSince(start) * 1000)
                    say("TRANSMIT ERROR after \(ms) ms: \(error)")
                    return
                }
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                say("< \(resp.hex)  (\(ms) ms)")
                if apdu.hasPrefix("E002"), let addr = Self.ethAddress(from: resp) { say("  address: 0x\(addr)") }
            }
        } catch {
            say("error: \(error)")
        }
    }

    /// Parses an ETH get-address response: pkLen | pubkey | addrLen | ascii addr | [chaincode] | SW
    static func ethAddress(from resp: Data) -> String? {
        let b = [UInt8](resp)
        guard b.count > 2, b[b.count - 2] == 0x90, b[b.count - 1] == 0x00, let pkLen = b.first else { return nil }
        let addrLenIdx = 1 + Int(pkLen)
        guard addrLenIdx < b.count else { return nil }
        let addrLen = Int(b[addrLenIdx])
        guard addrLenIdx + 1 + addrLen <= b.count - 2 else { return nil }
        return String(bytes: b[(addrLenIdx + 1)..<(addrLenIdx + 1 + addrLen)], encoding: .ascii)
    }
}

extension Data {
    init(hex: String) {
        let chars = Array(hex)
        self.init(stride(from: 0, to: chars.count, by: 2).map { UInt8(String(chars[$0...$0 + 1]), radix: 16)! })
    }
    var hex: String { map { String(format: "%02X", $0) }.joined() }
}

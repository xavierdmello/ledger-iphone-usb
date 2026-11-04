// Timed CCID button-wait test (EXPERIMENTS E1b). Needs the OpenPGP app open in its default Confirm-only PIN mode.
// Build: copy to main.swift, then swiftc -o /tmp/waittest main.swift
// Sign:  codesign -f -s - --entitlements app/LedgerProbe/LedgerProbe/LedgerProbe.entitlements /tmp/waittest
import Foundation
import CryptoTokenKit
setvbuf(stdout, nil, _IONBF, 0)
extension Data {
    init(hex: String) { let c = Array(hex); self.init(stride(from: 0, to: c.count, by: 2).map { UInt8(String(c[$0...$0 + 1]), radix: 16)! }) }
    var hex: String { map { String(format: "%02X", $0) }.joined() }
}
guard let mgr = TKSmartCardSlotManager.default else { print("manager nil"); exit(1) }
for _ in 0..<20 where mgr.slotNames.isEmpty { try await Task.sleep(nanoseconds: 250_000_000) }
guard let name = mgr.slotNames.first, let slot = mgr.slotNamed(name), let card = slot.makeSmartCard() else { print("no card, slots: \(mgr.slotNames)"); exit(2) }
print("reader:", name, "state:", slot.state.rawValue)
do {
    guard try await card.beginSession() else { print("session refused"); exit(4) }
    for apdu in ["00A4040006D27600012401", "EF20008100"] {
        let t = Date(); print("> \(apdu)  at \(t)")
        do {
            let r = try await card.transmit(Data(hex: apdu))
            print("< \(r.hex)  after \(String(format: "%.1f", Date().timeIntervalSince(t))) s")
        } catch {
            print("TRANSMIT ERROR after \(String(format: "%.1f", Date().timeIntervalSince(t))) s: \(error)")
            exit(5)
        }
    }
    card.endSession()
} catch { print("error:", error); exit(6) }

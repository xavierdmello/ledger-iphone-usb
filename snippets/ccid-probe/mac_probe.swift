// UNTESTED reference code. Mac-side CCID check with the same CryptoTokenKit calls the iOS app uses.
// Don't run with plain `swift`: without the smart-card entitlement the slot manager is nil (EXPERIMENTS E1a).
// Run:  swiftc -o /tmp/mac_probe <copy of this file named main.swift>
//       codesign -f -s - --entitlements app/LedgerProbe/LedgerProbe/LedgerProbe.entitlements /tmp/mac_probe
//       /tmp/mac_probe [APDU_HEX ...]
// Default APDUs: SELECT OpenPGP, then B0 01 (app name/version).
// Ledger must be plugged into the Mac, unlocked, with a CCID-enabled app open (e.g. OpenPGP).

import Foundation
import CryptoTokenKit

extension Data {
    init(hex: String) {
        let c = Array(hex)
        self.init(stride(from: 0, to: c.count, by: 2).map { UInt8(String(c[$0...$0 + 1]), radix: 16)! })
    }
    var hex: String { map { String(format: "%02X", $0) }.joined() }
}

let apdus = CommandLine.arguments.count > 1
    ? Array(CommandLine.arguments.dropFirst())
    : ["00A4040006D27600012401", "B0010000"]

guard let mgr = TKSmartCardSlotManager.default else {
    print("TKSmartCardSlotManager.default == nil")
    exit(1)
}

// The slot list can take a moment to populate after launch.
for _ in 0..<20 where mgr.slotNames.isEmpty {
    try await Task.sleep(nanoseconds: 250_000_000)
}
print("slots:", mgr.slotNames)

guard let name = mgr.slotNames.first(where: { $0.localizedCaseInsensitiveContains("ledger") }) ?? mgr.slotNames.first,
      let slot = mgr.slotNamed(name) else {
    print("no reader found")
    exit(2)
}
print("using:", name, "state:", slot.state.rawValue)

guard let card = slot.makeSmartCard() else {
    print("no card in slot (state \(slot.state.rawValue))")
    exit(3)
}

do {
    guard try await card.beginSession() else { print("session refused"); exit(4) }
    for apdu in apdus {
        let resp = try await card.transmit(Data(hex: apdu))
        print("> \(apdu)\n< \(resp.hex)")
    }
    card.endSession()
} catch {
    print("error:", error)
    exit(5)
}

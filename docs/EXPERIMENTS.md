# Experiment log

Record every hardware test here — including failures. Future decisions depend on what was actually observed, not what we expected.

**Never record seeds, PINs, passphrases, or full serial numbers.** Addresses from a throwaway passphrase identity are fine.

## Environment (fill in once)

| Item | Value |
|---|---|
| iPhone model / iOS version | iPhone 16 Plus (USB-C), iOS 27.0.1, Developer Mode on, paired |
| Apple developer account | Free (Personal Team) |
| Mac (chip, macOS, Xcode version) | Apple M3 Pro, macOS 27.0, Xcode 27.2, `xcode-select` set to Xcode, first-launch done. Ledger Wallet (renamed Ledger Live) installed. Docker and `pyscard` not installed; no code-signing identities yet (2026-11-04) |
| Ledger Nano S Plus firmware | ? |
| OpenPGP app version | Installed per user (version ?). Latest source reviewed is 3.1.0, marked unreleased |
| Cable | USB-C ↔ USB-C data cable ? |

## Build checks (no hardware)

- 2026-11-04: `snippets/ccid-probe/mac_probe.swift` and `ContentView.swift` (iOS 16 target) pass `swiftc -typecheck` with no errors. Neither has been run.
- 2026-11-04: `app/LedgerProbe` builds for `iphoneos` arm64 with `CODE_SIGNING_ALLOWED=NO` (`BUILD SUCCEEDED`). Rebuilt on Xcode 27.2 / iOS 27.2 SDK with the same result. Unsigned, so the `com.apple.security.smartcard` entitlement (assumption A2) is still untested.
- 2026-11-04: signed device build with the free Personal Team: `BUILD SUCCEEDED`, but **`com.apple.security.smartcard` was silently left out**. It's in our `.entitlements` file but absent from the `.xcent`, the signed app and the provisioning profile. The first install failed with CoreDevice error 4016 because the phone wasn't reachable. Whether iOS needs this entitlement is untested (A2): look for a nil slot manager on the first run.

## Results

Screenshot of E2a, E2 and E2b: `docs/evidence/2026-11-04-iphone-e2-e2b.png`.

| # | Date | Phase/step | Setup (device app, host, cable, build/commit) | Action | Observed (exact output, status words) | Assumption(s) tested | Verdict |
|---|---|---|---|---|---|---|---|
| E0 | | Optional FIDO check | Security Key app, iPhone Safari, `webauthn.io` | Register test credential | | A7, iPhone accepts Ledger over USB | |
| E1a | 2026-11-04 | P1.2 setup check | Nano S+ on Mac, USB PID `0x5000`, interfaces HID + vendor, no class `0x0B`, so OpenPGP not open | `swift mac_probe.swift`, then compiled and ad-hoc signed with `com.apple.security.smartcard` | Script: `TKSmartCardSlotManager.default == nil`. Signed binary: manager OK, `slots: []`, `no reader found` | A1 not yet tested | On macOS the entitlement is required, and ad-hoc signing is enough. Retest with OpenPGP open |
| E1 | 2026-11-04 | P1.2 Mac CCID check | OpenPGP app 3.1.0, Mac, Apple's default driver (`useIFDCCID` not set), ad-hoc-signed probe | `mac_probe` | `slots: ["Ledger Nano S+"]`, state 4, ATR `3B00`, interfaces HID + class `0x0B`. `00A4040006D27600012401` → `9000`. `B0010000` → `01074F70656E50475005332E312E3001029000` | A1 (Mac only) | **PASS on Mac** |
| E1b | 2026-11-04 | P1 button wait, Mac | OpenPGP app 3.1.0, Mac, Apple's default driver | SELECT, `EF20008100`, no button pressed | SELECT `9000` in 0.0 s. `EF20008100`: `TRANSMIT ERROR after 5.1 s: Error Domain=CryptoTokenKit Code=-2` | A4 (Mac only) | **FAIL on Mac: gave up after about 5 s.** iPhone untested |
| E1c | 2026-11-04 | P1 quick-press attempt, Mac | Same as E1b, no replug or app restart since E1b | Started the timed test again | Reader still listed, state 4, but `beginSession` failed: `CryptoTokenKit Code=-2`. No APDU was sent | Recovery after a timeout | **Inconclusive for quick press.** The connection may stay broken after a timeout; cause unconfirmed |
| E1d | 2026-11-04 | P1 recovery check, Mac | User quit and reopened OpenPGP, Ledger not unplugged | Timed test, then `mac_probe` three times | Right after reopening: `no card, slots: ["Ledger Nano S+"]` (exit 2). Then 3/3 probe runs: state 4, SELECT `9000`, `B001` `...9000` | Recovery after a timeout | **PASS.** Reopening the app recovers it; the reader needs a moment first. Quick press still untested |
| E1e | 2026-11-04 | P1 quick press, Mac | OpenPGP app 3.1.0, Mac, Apple's default driver | SELECT, `EF20008100`, user pressed No quickly | SELECT `9000` in 0.0 s. `EF20008100` → `6985` after 2.3 s | A4 (Mac only) | **PASS.** A reply after a button press gets through in under 5 s, which points to a limit of about 5 s on silent waits. The exact limit hasn't been measured |
| E2a | 2026-11-04 | P1.4 iOS sees reader | iPhone 16 Plus, iOS 27.0.1, direct USB-C, OpenPGP 3.1.0, free Personal Team build without `com.apple.security.smartcard` | List readers, before and after plugging in | Before: `slots: []`. After: `slots: ["Ledger Nano S+"]`, `Ledger Nano S+ state=4` | A1, A2, A7 | **PASS. iOS sees the Ledger as a reader with a valid card, and no entitlement or paid account was needed** |
| E2 | 2026-11-04 | P1.4 iPhone probe | Same setup as E2a | Probe | `00A4040006D27600012401` → `9000` (7 ms). `B0010000` → `01074F70656E50475005332E312E3001029000` (4 ms) | A1, A2, A3 (basic), A7 | **PASS. Raw commands work between an iPhone app and a Ledger over USB-C, byte-identical to the Mac reply** |
| E2b | 2026-11-04 | P1 button wait, iPhone | Same setup as E2a | SELECT + `EF20008100` twice: first a quick Yes, then no press | Quick Yes: `9000` after 3483 ms. No press: `TRANSMIT ERROR after 5082 ms: Error Domain=CryptoTokenKit Code=-2` | A4 | **Same limit as Mac: a press inside it works, and silence fails at about 5.1 s.** Consistent on both platforms, so very likely a system limit |
| E2c | 2026-11-04 | P1 repeat runs and ETH commands on OpenPGP, iPhone | Same setup as E2a | Reopened OpenPGP, repeated tests, tapped both ETH address buttons | Probe OK. `EF20008100`: Yes `9000` (1428 ms), No `6985` (1755 ms, 1425 ms). `E002...` silent and confirm both `6E00` (6 ms, 4 ms) | A1, A4 | **As expected.** Recovery works on iPhone, and OpenPGP rejects Ethereum commands because of their CLA |
| E2 | | P1.4 iPhone probe | OpenPGP app, iPhone | Probe | | A1, A2, A5, A7 | |
| E3 | | P2.3 silent get-address | ETH+CCID build | `E0020000…` | | A3, A8 | |
| E4 | | P2.3 confirm get-address | ETH+CCID build | `E0020100…`, wait 30 s | | A4 | |
| E5 | | P2.4 address match | Mac official vs iPhone | compare | | done-criterion | |

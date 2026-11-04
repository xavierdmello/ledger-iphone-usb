# Experiment log

Record every hardware test here — including failures. Future decisions depend on what was actually observed, not what we expected.

**Never record seeds, PINs, passphrases, or full serial numbers.** Addresses from a throwaway passphrase identity are fine.

## Environment (fill in once)

| Item | Value |
|---|---|
| iPhone model / iOS version | iPhone 16 Plus (USB-C), "latest iOS" per user on 2026-11-04 (exact version ?) |
| Apple developer account | free / paid ? |
| Mac (chip, macOS, Xcode version) | Apple M3 Pro, macOS 27.0, Xcode 27.2, `xcode-select` set to Xcode, first-launch done. Ledger Wallet (renamed Ledger Live) installed. Docker and `pyscard` not installed; no code-signing identities yet (2026-11-04) |
| Ledger Nano S Plus firmware | ? |
| OpenPGP app version | Installed per user (version ?). Latest source reviewed is 3.1.0, marked unreleased |
| Cable | USB-C ↔ USB-C data cable ? |

## Build checks (no hardware)

- 2026-11-04: `snippets/ccid-probe/mac_probe.swift` and `ContentView.swift` (iOS 16 target) pass `swiftc -typecheck` with no errors. Neither has been run.
- 2026-11-04: `app/LedgerProbe` builds for `iphoneos` arm64 with `CODE_SIGNING_ALLOWED=NO` (`BUILD SUCCEEDED`). Rebuilt on Xcode 27.2 / iOS 27.2 SDK with the same result. Unsigned, so the `com.apple.security.smartcard` entitlement (assumption A2) is still untested.

## Results

| # | Date | Phase/step | Setup (device app, host, cable, build/commit) | Action | Observed (exact output, status words) | Assumption(s) tested | Verdict |
|---|---|---|---|---|---|---|---|
| E0 | | Optional FIDO check | Security Key app, iPhone Safari, `webauthn.io` | Register test credential | | A7, iPhone accepts Ledger over USB | |
| E1a | 2026-11-04 | P1.2 setup check | Nano S+ on Mac, USB PID `0x5000`, interfaces HID + vendor, no class `0x0B`, so OpenPGP not open | `swift mac_probe.swift`, then compiled and ad-hoc signed with `com.apple.security.smartcard` | Script: `TKSmartCardSlotManager.default == nil`. Signed binary: manager OK, `slots: []`, `no reader found` | A1 not yet tested | On macOS the entitlement is required, and ad-hoc signing is enough. Retest with OpenPGP open |
| E1 | | P1.2 Mac CCID check | OpenPGP app, Mac | `mac_probe` | | A1 (partial) | |
| E1b | | P1 button wait, Mac | OpenPGP app, Mac, Apple driver | SELECT, `EF20008100`, wait 30 s and 2 min, Yes/No | | A4 | |
| E2b | | P1 button wait, iPhone | OpenPGP app, iPhone | SELECT, `EF20008100`, wait 30 s and 2 min, Yes/No | | A4 | |
| E2 | | P1.4 iPhone probe | OpenPGP app, iPhone | Probe | | A1, A2, A5, A7 | |
| E3 | | P2.3 silent get-address | ETH+CCID build | `E0020000…` | | A3, A8 | |
| E4 | | P2.3 confirm get-address | ETH+CCID build | `E0020100…`, wait 30 s | | A4 | |
| E5 | | P2.4 address match | Mac official vs iPhone | compare | | done-criterion | |

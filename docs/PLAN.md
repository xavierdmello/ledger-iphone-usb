# 0→1 plan: iPhone ↔ Ledger Nano S Plus over USB

**Done when:** an app on the iPhone fetches the ETH address for `m/44'/60'/0'/0/0` from the Nano S Plus **over a USB cable**, the Ledger screen confirms it, and it **matches** the address the official app shows on the Mac.

**Approach in one sentence:** we swap the transport, not the protocol — the Ledger app exposes a USB **smart-card (CCID)** interface, iOS's built-in CCID support (CryptoTokenKit, iOS 16+) hands our app a raw APDU pipe, and the APDU bytes are identical to what Ledger Live sends over HID on a Mac.

Background: [`RESEARCH.md`](RESEARCH.md) · byte formats: [`PROTOCOLS.md`](PROTOCOLS.md) · why this route: [`DECISIONS.md`](DECISIONS.md) D3–D8 · alternatives: [`IDEAS.md`](IDEAS.md) · results go in [`EXPERIMENTS.md`](EXPERIMENTS.md).

---

## Inputs still needed from the user

- [ ] iPhone model + iOS version (USB-C iPhone 15+ is the proven path; Lightning needs Apple's **powered** Lightning to USB 3 Camera Adapter and is less certain)
- [ ] Apple developer account: free (Personal Team) or paid ($99/yr) — matters for the `com.apple.security.smartcard` entitlement
- [ ] Mac: Apple Silicon or Intel; Xcode installed? Docker installed?
- [ ] Nano S Plus firmware version (device: Settings → About)
- [ ] A USB-C ↔ USB-C **data** cable (not charge-only)
- [ ] Throwaway BIP39 passphrase identity for testing (recommended, see D12)

## What changes vs. normal Mac use

| Layer | Mac today | iPhone 0→1 | Changed? |
|---|---|---|---|
| Seed, PIN, secure screen, buttons | In the secure element | Same | No |
| Ledger OS | Official | Same, unmodified | No |
| App on the Ledger | Ledger-signed ETH app | Phase 1: Ledger's OpenPGP app. Phase 2: **our build** of the ETH app (+1 Makefile line) | Phase 2 |
| APDU protocol | ETH app command set | Identical bytes | No |
| USB presentation | HID (+WebUSB, U2F) | **CCID smart-card reader** (HID etc. still present) | Yes |
| OS layer | macOS generic HID for any app | iOS smart-card subsystem (CryptoTokenKit) | Yes |
| Host app | Ledger Live | Our app, installed via Xcode | Yes |
| Physical | Mac USB | iPhone USB-C powers the Ledger (declares 100 mA) | Minor |

---

## Phase 0 — setup (≈15 min)

1. Install Xcode, Ledger Live (desktop), Docker on the Mac.
2. iPhone: Settings → Privacy & Security → **Developer Mode** on (appears after first Xcode connection).
3. Pair the iPhone with Xcode by cable once, then Xcode → Window → Devices and Simulators → **Connect via network** (the phone's port will be busy with the Ledger during tests).
4. Ledger Live: install the **OpenPGP** app on the Nano S Plus (if not listed, enable Ledger Live's developer mode under Settings → Experimental features).

## Phase 1 — does iOS see a Ledger reader? (≈30 min, no Ledger build)

1. Plug the Nano S Plus into the **Mac**, unlock, **open the OpenPGP app** (CCID only exists while that app runs; dashboard is HID only).
2. Mac check: `swift snippets/ccid-probe/mac_probe.swift` (or `python3 snippets/ccid-probe/mac_probe.py` with `pyscard`). Expect a reader name, `9000` for SELECT OpenPGP. Positive = Ledger side works. Negative doesn't rule out iOS (driver stacks may differ) — continue anyway.
3. Create the iOS probe app (SwiftUI, iOS 16+, entitlement `com.apple.security.smartcard`; start from `snippets/ccid-probe/ContentView.swift`). Install over Wi-Fi.
4. Plug the Ledger into the **iPhone**, OpenPGP app open, tap **Probe**.
5. **Success:** a slot name appears, `00A4040006D27600012401` → `…9000`, `B0010000` → app name/version + `9000`.
6. Log everything in `EXPERIMENTS.md`.

## Phase 2 — real Ethereum (≈1–2 h)

1. **First, record the reference address:** with the *official* ETH app, Ledger Live (Mac) → account 1 → receive → verify on device. Note `m/44'/60'/0'/0/0`. (Do this under the throwaway passphrase if using one.)
2. Clone `LedgerHQ/app-ethereum`, add `ENABLE_USB_CCID = 1` to `Makefile`, build in Ledger's dev-tools image for Nano S Plus (`BOLOS_SDK=$NANOSP_SDK`), sideload (`make load` / `ledgerblue` / `ledgerctl` — check current Ledger docs). PIN required; app shows "not genuine". **Do not install a custom CA.**
3. iPhone probe: send `E002000015058000002C8000003C800000000000000000000000` (silent), then `E002010015058000002C8000003C800000000000000000000000` (display + confirm on device).
4. **Done** when the returned address equals the reference address and the Ledger screen shows the same.

## Assumptions (riskiest first) and how each is tested

| # | Assumption | Why we believe it | If false | Test |
|---|---|---|---|---|
| 1 | iOS's CCID driver accepts the Ledger's CCID interface (composite device) | iOS 16+ supports class-compliant readers; Ledger descriptor is standard (class 0x0B, T=0, short-APDU level) | No slot appears → tweak descriptor / VID-PID impersonation → translator dongle | Phase 1 step 4 |
| 2 | Our app may use the API (`TKSmartCardSlotManager.default` non-nil) | Yubico SDK + shipping wallets use `com.apple.security.smartcard` on USB-C iPhones | nil → entitlement issue; sources conflict; free Apple ID may not sign it → paid account | Phase 1 step 3 |
| 3 | APDUs pass through unmodified | APDU-level reader; Ledger APDUs ≤255 bytes | T=0 case-4 Le handling / `61xx`/`6Cxx` weirdness | Phase 2 step 3 (with/without Le) |
| 4 | Waiting for a button press doesn't time out | Unknown (HID waits forever; CCID expects time extensions) | Display/confirm requests fail → shorter flows, timeout tuning, check SDK `lib_ccid` WTX | Phase 2 step 3 (wait 30 s before pressing) |
| 5 | iOS's smart-card subsystem doesn't interfere | Unverified | Auto-probe APDUs / session contention | Log all traffic |
| 6 | Re-enumeration when switching Ledger apps is handled | Unverified | Slot disappears/reappears; app must observe `slotNames` | Plug on dashboard, then open app |
| 7 | Power + cable OK | USB-C iPhones supply ≥100 mA easily | Charge-only cable; Lightning needs powered adapter | Use a data cable |
| 8 | Sideloading works on Nano S Plus | Ledger docs | Replaces official ETH app (same name) | Reinstall official from Ledger Live to revert |

Why this order: Phase 1 uses an **official** app → isolates iOS acceptance (1, 2, 5, 7) from our own build (3, 4, 8). The Mac check isolates "Ledger works" from "iOS accepts it". One variable per step.

## If it fails

| Symptom | Next move |
|---|---|
| `TKSmartCardSlotManager.default == nil` | Add/remove entitlement; check signed entitlements (`codesign -d --entitlements :- App.app`); paid account |
| No slot ever appears (but a known-good USB-C reader/YubiKey works with the same app) | iOS rejects Ledger's reader → descriptor tweaks (`dwFeatures`, protocols), VID/PID impersonation → **CCID translator dongle** (RP2040 USB-host board, same iOS code) → MIDI dongle |
| Slot appears, transmit errors | Check APDU case/Le, session handling, `slot.state` |
| Timeouts on confirm | Measure; implement/verify CCID time extension; UX that avoids long waits |

## After 0→1 (LATER)

1. Sign a transaction (ETH `E0 04`) end-to-end on testnet.
2. Choose product track (D7): upstream CCID in official apps + Ledger Live transport, vs BLE dongle; prototype a Ledger Live fork or IPA injection (IDEAS D2/D4).
3. Optional side tracks: TrollStore raw USB on an old iPhone; BLE fake-Nano-X bridge with `fake_nano_x.py` + `ledgerblue`.

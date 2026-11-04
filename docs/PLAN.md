# 0→1 plan: iPhone ↔ Ledger Nano S Plus over USB

**Done when:** an app on the iPhone fetches the ETH address for `m/44'/60'/0'/0/0` from the Nano S Plus **over a USB cable**, the Ledger screen confirms it, and it **matches** the address the official app shows on the Mac.

**Approach in one sentence:** we swap the transport, not the protocol — the Ledger app exposes a USB **smart-card (CCID)** interface, iOS's built-in CCID support (CryptoTokenKit, iOS 16+) hands our app a raw APDU pipe, and the APDU bytes are identical to what Ledger Live sends over HID on a Mac.

Background: [`RESEARCH.md`](RESEARCH.md) · byte formats: [`PROTOCOLS.md`](PROTOCOLS.md) · why this route: [`DECISIONS.md`](DECISIONS.md) D3–D8 · alternatives: [`IDEAS.md`](IDEAS.md) · results go in [`EXPERIMENTS.md`](EXPERIMENTS.md).

---

## Current status (last updated 2026-11-04) — start here if picking this up cold

**Where we are:** Phase 1, no real hardware test has passed or failed yet. Work is on branch `phase1/ios-probe-app`; check `git status` for what's committed.

**Done**
- iOS probe app at `app/LedgerProbe`, builds unsigned for device on Xcode 27.2.
- Mac probe compiles and runs when ad-hoc signed (E1a); plain `swift` doesn't work.
- Reviewed Security Key (RESEARCH §3.6), current CCID code (§3.7) and `app-openpgp` (§3.8).
- Mac: Xcode 27.2, first-launch finished, Ledger Wallet (the renamed Ledger Live) installed. OpenPGP installed on the Ledger (per user). iPhone 16 Plus paired with Xcode.

**Next steps, in order**
1. User opens OpenPGP on the Ledger, plugged into the Mac and unlocked. Run the signed Mac probe (E1), then the button wait `EF20008100` (E1b).
2. User finishes iPhone setup: Apple ID in Xcode, Apple Development certificate, Developer Mode, Wi-Fi connection. Xcode currently lists the phone as unavailable, and there are no signing identities.
3. Add the button-wait test to the iOS app (the user said "not yet" on 2026-11-04, so it's held until this step), sign, install, run E2 and E2b with the Ledger on the iPhone.
4. Install Docker only if step 3 works, then Phase 2. Then a testnet ETH send (`docs/DECISIONS.md` D15).

**Don't install Docker yet.** It's only for Phase 2.

## Inputs still needed from the user

- [x] iPhone model: iPhone 16 Plus, USB-C. Exact iOS version still needed.
- [ ] Apple developer account: free (Personal Team) or paid ($99/yr) — matters for the `com.apple.security.smartcard` entitlement
- [x] Mac: Apple Silicon (M3 Pro), Xcode 27.2. Docker not installed, and not needed until Phase 2.
- [ ] Nano S Plus firmware version (device: Settings → About)
- [ ] A USB-C ↔ USB-C **data** cable (not charge-only)
- [ ] Throwaway BIP39 passphrase identity for testing (recommended, see D12)

## What changes vs. normal Mac use

| Layer | Mac today | iPhone 0→1 | Changed? |
|---|---|---|---|
| Seed, PIN, secure screen, buttons | In the secure element | Same | No |
| Ledger OS | Official | Same, unmodified | No |
| App on the Ledger | Ledger-signed ETH app | Phase 1: Ledger's OpenPGP app. Phase 2: **our build** of the ETH app (about 3 Makefile lines) | Phase 2 |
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

## Optional first check — does the iPhone accept the Ledger at all? (≈10 min, no Xcode)

Install Ledger's official **Security Key** app, plug the Ledger into the iPhone, open it, and register a test credential at `webauthn.io` in Safari with discoverable credentials off. Success shows the phone powers and accepts the Ledger over this cable. It doesn't test CCID, and a failure doesn't rule CCID out. See D13.

## Phase 1 — does iOS see a Ledger reader? (≈30 min, no Ledger build)

1. Plug the Nano S Plus into the **Mac**, unlock, **open the OpenPGP app** (CCID only exists while that app runs; dashboard is HID only).
2. Mac check: compile `snippets/ccid-probe/mac_probe.swift` with `swiftc`, then sign it with `codesign -f -s - --entitlements app/LedgerProbe/LedgerProbe/LedgerProbe.entitlements <binary>`. Running it with plain `swift` returns a nil slot manager (E1a). Or use `python3 snippets/ccid-probe/mac_probe.py` with `pyscard`. Expect a reader name, `9000` for SELECT OpenPGP. Positive = Ledger side works. Negative doesn't rule out iOS (driver stacks may differ) — continue anyway.
3. iOS probe app: created at `app/LedgerProbe` (SwiftUI, iOS 16+, entitlement `com.apple.security.smartcard`, from `snippets/ccid-probe/ContentView.swift`). Builds unsigned; still needs a signing team in Xcode, then install over Wi-Fi.
4. Plug the Ledger into the **iPhone**, OpenPGP app open, tap **Probe**.
5. **Success:** a slot name appears, `00A4040006D27600012401` → `…9000`, `B0010000` → app name/version + `9000`.
   - **Button-wait test (A4), no custom build:** after SELECT, send `EF20008100`, wait 30 s and then 2 min with "Confirm PIN" on screen, and press Yes (`9000`) or No (`6985`). Run on the Mac first, then the iPhone. Failing this means signing needs time extensions added.
   - On the Mac, test Apple's default driver first. It predicts iOS better than the IFD driver (RESEARCH §3.8).
6. Log everything in `EXPERIMENTS.md`.

## Phase 2 — real Ethereum (≈1–2 h)

1. **First, record the reference address:** with the *official* ETH app, Ledger Live (Mac) → account 1 → receive → verify on device. Note `m/44'/60'/0'/0/0`. (Do this under the throwaway passphrase if using one.)
2. Clone `LedgerHQ/app-ethereum`, add `ENABLE_USB_CCID = 1`, `DISABLE_STANDARD_WEBUSB = 1` (shares endpoints with CCID) and likely `DISABLE_OS_IO_STACK_USE = 1` to `Makefile` (RESEARCH §3.8), build in Ledger's dev-tools image for Nano S Plus (`BOLOS_SDK=$NANOSP_SDK`), sideload (`make load` / `ledgerblue` / `ledgerctl` — check current Ledger docs). PIN required; app shows "not genuine". **Do not install a custom CA.**
3. iPhone probe: send `E002000015058000002C8000003C800000000000000000000000` (silent), then `E002010015058000002C8000003C800000000000000000000000` (display + confirm on device).
4. **Done** when the returned address equals the reference address and the Ledger screen shows the same.

## Assumptions (riskiest first) and how each is tested

| # | Assumption | Why we believe it | If false | Test |
|---|---|---|---|---|
| 1 | iOS's CCID driver accepts the Ledger's CCID interface (composite device) | iOS 16+ supports class-compliant readers; Ledger descriptor is standard (class 0x0B, T=0, short-APDU level) | No slot appears → tweak descriptor / VID-PID impersonation → translator dongle | Phase 1 step 4 |
| 2 | Our app may use the API (`TKSmartCardSlotManager.default` non-nil) | Yubico SDK + shipping wallets use `com.apple.security.smartcard` on USB-C iPhones | nil → entitlement issue; sources conflict; free Apple ID may not sign it → paid account | Phase 1 step 3 |
| 3 | APDUs pass through unmodified | APDU-level reader; Ledger APDUs ≤255 bytes | T=0 case-4 Le handling / `61xx`/`6Cxx` weirdness | Phase 2 step 3 (with/without Le) |
| 4 | Waiting for a button press doesn't time out | Unknown, and a real risk: the current SDK sends no CCID time extensions (RESEARCH §3.7), so the host's timeout decides | Display/confirm requests fail → add time extensions in our build, or find another transport. Would block signing | Phase 2 step 3 (wait 30 s and longer before pressing) |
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

# Decision & Q&A log

Questions the user asked and the answers/decisions reached, with reasoning. When a question comes up again, start here. Add new entries at the bottom (newest last), with a date.

---

### D1 — Goal and scope (2026-11-04)
**Goal:** connect a USB-only Ledger to an iPhone. "0 to 1 side project, hacky if needed"; jailbreak or not, everything allowed; shippability later.
**0→1 definition (agreed):** an app on the iPhone fetches an ETH address from the Ledger **over a USB cable**, confirmed on the Ledger screen, matching the address the Mac shows. "Your own app" is fine for the POC; Ledger Live / MetaMask would be a bonus.

### D2 — The user's device is a **Nano S Plus** (not the original Nano S)
Consequences (all positive):
- Current SDK: CCID is one Makefile line (`ENABLE_USB_CCID = 1`); legacy Nano S needed `HAVE_USB_CLASS_CCID` + endpoint flags.
- USB-C → direct USB-C↔USB-C cable to iPhone 15+.
- Ledger's official **OpenPGP** app supports `nanos+` and is already CCID → zero-build smoke test.
- Still supported by Ledger (apps updated), sideloading allowed, more memory. Nano S frozen-app / EOL gotchas don't apply.
- Still no Bluetooth → BLE ideas unchanged; a BLE emulator must still pose as Nano X (no S Plus BLE identity exists).

### D3 — Primary route: CCID (smart card) + CryptoTokenKit + own iOS app
**Why:** it's the only USB channel iOS officially opens to apps whose abstraction *is* APDU-in/APDU-out — exactly the Ledger's native protocol (minimal impedance mismatch). No extra hardware, no jailbreak, no MFi. The Ledger SDK already ships the CCID class; we just turn it on. Searches found no one who has tried it (open territory, also unvalidated).

### D4 — Ledger Live / MetaMask: deferred, and why they're not "super hard" but a different problem
- As shipped, both speak **only BLE on iOS**. No USB work changes that.
- To use them over USB: fork and add a CCID transport. Transport is small (~150 lines); real cost is building/signing big React Native repos. Medium, mostly build-system pain. Do it after the probe works.
- Without forking: BLE fake-Nano-X bridge (arguably the easiest end-to-end demo of anything — an evening with a laptop — but not USB-to-phone), or IPA injection (IDEAS D4).

### D5 — "Do we need to run an app on the Ledger? Why can't we use the ETH app?"
- An app is **always** open when using a Ledger (also on Mac). Whatever app is open defines the USB interfaces (the USB stack lives in the app).
- **We do use the ETH app's code** — just not Ledger's signed build, because it lacks CCID. Official ETH app exposes HID + WebUSB + U2F:
  - HID, WebUSB → no iOS API.
  - U2F → only via the system WebAuthn ceremony; the old scramble-key APDU tunnel is gone from the current SDK, so the ETH app rejects those messages.
  - CCID → usable by iOS apps, but not in the official build.
- The OpenPGP app in Phase 1 is only a test fixture to check "does iOS see a Ledger reader"; it can't sign ETH.
- Ways around: (1) rebuild ETH with one line (`ENABLE_USB_CCID = 1`) — keeps HID for Mac; (2) keep official app + translator dongle; (3) jailbreak/TrollStore raw USB.

### D6 — "Wouldn't a different app give a different ETH account?" → **No** (user pressed "100%?" — yes)
- Keys come from the device-wide BIP39 seed → BIP32 master ("god key") → BIP44 path. The seed/master live in the Ledger OS; apps ask the OS to derive (curve, path). The derivation has **no app-identity input**. The OS only enforces per-app path allowlists (ETH app: `44'/60'`, `45'`, `12381/3600`) — out-of-policy = error, never a different key.
- Proof of independence: restoring the same 24 words on any device/wallet reproduces the same addresses.
- What *does* change accounts: BIP39 passphrase (new seed), different path (Ledger Live `m/44'/60'/x'/0/0` vs MetaMask `m/44'/60'/0'/0/x`; both agree on `m/44'/60'/0'/0/0`), different curve/address code.
- Don't trust, verify: compare `m/44'/60'/0'/0/0` from official app (Mac) vs rebuilt app (iPhone) — this is the Phase 2 success test.
- Flip side: because it IS the same account, a malicious build could leak keys for its allowed paths → build from Ledger's public source with only the one-line diff, in Ledger's Docker image; first tests behind a throwaway BIP39 passphrase.

### D7 — UX trade-off: "two extra apps?" → pushback in both directions
- Ledger side is a **swap**, not an extra app (rebuilt ETH still works with Ledger Live on Mac). Real costs: "not genuine" warning, PIN per install, Ledger Live may "update" it back, trust in a non-Ledger build — and it's **one rebuild per chain** (bigger than the user listed).
- iPhone side: some app is always needed (Ledger Live/MetaMask are apps); question is only whether it's *extra* — depends on where the CCID transport lives.
- Recommendation: POC stays rebuilt-ETH + own app. Product = two tracks: (1) software — upstream `ENABLE_USB_CCID = 1` to Ledger's official apps + CCID transport in Ledger Live iOS (zero extra apps, zero gadget, needs Ledger's yes); (2) hardware — BLE fake-Nano-X dongle (needs nobody's permission, zero extra apps). See IDEAS end-state table. A working probe = evidence for the upstream PR.

### D8 — Do jailbreak/TrollStore/hardware methods beat the CCID plan?
Not for the stated 0→1. Specific axes where others win:
- Jailbreak/TrollStore: stock Ledger apps, all chains, no driver uncertainty — but only on old-iOS phones, never shippable. Side track only if an old iPhone is available.
- CCID translator dongle: stock Ledger apps + we control what iOS sees; same iOS code → FALLBACK #1.
- BLE dongle: zero extra apps → product alternative; not USB.
- MIDI dongle: most iOS-certain dongle → FALLBACK #2.
Order: run 30-min CCID test first (cheapest, answers riskiest question) → rebuild ETH → if iOS rejects the Ledger reader, translator dongle.

### D9 — What is TrollStore
Permanent IPA installer (opa334) abusing CoreTrust bugs (CVE-2022-26766, CVE-2023-41991) so fake-signed apps are trusted as system-signed: permanent installs + **arbitrary (incl. private) entitlements**. Not a jailbreak. Only iOS 14.0b2–16.6.1, 16.7 RC, 17.0; fixed 17.0.1; can't downgrade. Useful for: our app gets raw USB entitlements → talks to official Ledger apps like a Mac does. Dedicated old phone only.

### D10 — "Isn't sideloading a thing now?" → yes, but it's distribution, not permissions
Xcode/free or paid Apple ID, AltStore/SideStore, EU marketplaces + web distribution, enterprise-cert services. All sign with an Apple-issued profile, and iOS checks entitlements against it — private entitlements (raw USB user clients) can't be in any developer profile. Sideloaded "crazy stuff" (emulators, JIT, tweaked IPAs) still runs in the sandbox. Sideloading helps us with: installing the probe app; later distribution; IPA injection into official Ledger Live/MetaMask (IDEAS D4).

### D11 — Work location and repo
- Repo: `xavierdmello/ledger-ios-usb` (private, created 2026-11-04). The cloud session that did the research was started in an unrelated repo (`xavierdmello/flappy-theo`) which was never modified; it couldn't be detached mid-session.
- **Move hands-on work to a local Claude Code session on the user's Mac.** The cloud container is Linux: no Xcode, can't build/sign/install iOS apps, can't see the iPhone or Ledger. Locally Claude can `xcodebuild`, install via `xcrun devicectl`, read logs, run the Mac CCID check, build the Ledger app in Docker, sideload, and read addresses.
- **Tip:** the iPhone has one port (occupied by the Ledger during tests) → pair iPhone with Xcode over Wi-Fi once ("Connect via network") so install/debug works wirelessly.
- All research was written into `docs/` before switching so nothing is lost (user requirement: past research dictates future work).
- The Xcode project is to be created by the local session (it can compile/verify immediately); `snippets/` has untested reference code.

### D12 — Safety invariants (apply to all work)
- Seed, PIN, secure screen + buttons are untouched; every signature still needs on-device confirmation. Always read what the Ledger screen shows.
- Ledger OS never modified; **never install a custom CA** (breaks Genuine Check).
- Reversible: delete sideloaded app, reinstall official from Ledger Live.
- Sideloaded builds: public source + minimal diff + Ledger's Docker builder; test behind a throwaway passphrase first.
- Never paste seeds/PINs/passphrases into chats, logs, issues or commits.

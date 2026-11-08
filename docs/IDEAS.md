# Idea tree — every route considered

The user asked for an exhaustive, "never say never" brainstorm. Nothing here is ruled out permanently; each idea has a status and the reason for it, so future decisions can revisit them. Evidence and sources are in [`RESEARCH.md`](RESEARCH.md); byte formats in [`PROTOCOLS.md`](PROTOCOLS.md).

**Status tags:** **ACTIVE** (current plan) · **FALLBACK** (next if active fails) · **LATER** (after 0→1) · **PARKED** (viable, not prioritized) · **WEAK** (blocked by a known finding; revisit only if that finding changes) · **WILD** (low bandwidth / silly but technically real)

---

## Ranked shortlist (from the founding session)

| # | Path | Extra HW | Jailbreak? | Works with existing iOS wallets? | Effort | Biggest unknown | Status |
|---|---|---|---|---|---|---|---|
| 1 | Ledger app with CCID → CryptoTokenKit (own iOS app) | cable only | no | own app / LL fork | M | iOS CCID driver accepts Ledger descriptor | **ACTIVE** |
| 2 | BLE "fake Nano X" bridge | Pi Zero 2 W / ESP32-S3 / Android | no | **yes** (Ledger Live, MetaMask, Bluefy dApps) | S | wallets confused by S Plus firmware behind Nano X UUID | PARKED (best zero-app product option) |
| 3 | CCID translator dongle (RP2040 USB-host board / Linux SBC) | ~$15 board | no | own app | M | low — we control the descriptor | **FALLBACK #1** |
| 4 | Wi-Fi/HTTP bridge + self-built Ledger Live | laptop / Pi / ESP32-S3 | no | Ledger Live (self-built) | S–M | none (known protocol) | PARKED (testing tool) |
| 5 | MIDI SysEx (dongle, or Ledger app class) | board or none | no | own app | M | low | FALLBACK #2 (as dongle) |
| 6 | QR air-gap relay box | Pi Zero + camera + screen | no | **yes** (QR-signer wallets) | M–L | UR plumbing | PARKED |
| 7 | WebAuthn/U2F tunnel in Safari | none | no | web only | M | tunnel removed from SDK; sheet per APDU | WEAK |
| 8 | PTP camera (Ledger app or dongle) | none / board | no | own app | M–L | ICC session quirks | PARKED |
| 9 | TrollStore / jailbreak raw USB | old-firmware iPhone | yes / TrollStore | via tweak | M | sourcing device | PARKED (side track if old iPhone available) |

### How the alternatives compare to the ACTIVE plan

| Method | Stock Ledger apps (all chains, genuine) | No extra HW | Any modern iPhone | Beats ACTIVE? |
|---|---|---|---|---|
| CCID Ledger app (ACTIVE) | ✗ one-line rebuild **per chain** | ✓ | ✓ (USB-C) | baseline |
| Jailbreak / TrollStore | ✓ | ✓ | ✗ old iOS only | On device side yes; never shippable |
| CCID translator dongle | ✓ | ✗ | ✓ | Yes if a gadget is acceptable; same iOS code |
| BLE dongle | ✓ | ✗ (+battery) | ✓ | On UX yes (zero extra apps); not USB to phone |
| MIDI/PTP/Ethernet as Ledger app class | ✗ rebuild + new class code | ✓ | ✓ | No — CCID is one flag, these are new USB classes |
| MIDI dongle | ✓ | ✗ | ✓ | Only as the most iOS-certain dongle |
| WebAuthn tunnel | ✗ custom app work | ✓ | ✓ (USB-C) | No (but only no-iOS-app route) |

### End-state UX options (what a user would eventually need)

| Setup | Ledger-side change | Extra iPhone app | Extra hardware | Depends on |
|---|---|---|---|---|
| **POC now:** rebuilt ETH app + our app | swap (per chain) | yes | no | nobody |
| **Ideal:** CCID in official Ledger apps + CCID transport upstream in Ledger Live iOS | none | none | none | Ledger accepting 2 PRs |
| Official CCID app + our app | none | yes | no | Ledger accepting 1-line PR |
| BLE fake-Nano-X dongle | none | none | yes | nobody |
| USB-Ethernet dongle + Safari page | none | none | yes | iOS Ethernet-gadget reliability |
| CCID dongle + our app | none | yes | yes | nobody |

---

## A. Make the Ledger itself speak an iOS-supported USB class (sideloaded app; Nano S / S Plus only)

- **A1. CCID → CryptoTokenKit — ACTIVE.** `ENABLE_USB_CCID = 1` (current SDK) / `HAVE_USB_CLASS_CCID` (legacy Nano S SDK). iOS: `slotNames` → `makeSmartCard()` → `transmit`.
  - Composite device: keep HID/WebUSB/U2F for desktop + add CCID for iPhone in the same build.
  - Zero-build smoke test: Ledger's official OpenPGP app is already CCID.
  - If iOS rejects: tweak `dwFeatures` (TPDU vs short vs extended APDU level), voltage/clock fields, protocols, or override VID/PID to mimic a known-good reader.
  - Same code later handles Stax/Flex over NFC via iOS 26 `createNFCSlot` (irrelevant for S Plus, which has no NFC).
  - Cost: one rebuild per chain (ETH, BTC, SOL…); "not genuine" warning; Ledger Live may "update" it back to official.
- **A1b. Stock OpenPGP as a blind secp256k1 signer — DEMO ONLY.** New key, no transaction on screen (RESEARCH §3.8).
- **A2. U2F/WebAuthn tunnel — WEAK.** Not to be confused with Ledger's official Security Key app, which does FIDO login only (D13). Historical scramble-key tunnel (`hw-transport-webauthn`) is gone from the current SDK; stock ETH app rejects WebAuthn messages.
  - Revive by writing a custom tunnel in a Ledger app (credential ID = APDU, response in signature / extension output; batch several APDUs per ceremony to reduce sheets).
  - Native variant via `ASAuthorizationSecurityKeyPublicKeyCredentialProvider`.
  - Upside: only route with **no iOS app** (pure Safari page). Downside: system sheet per call.
- **A3. PTP camera — PARKED.** Write a minimal PTP responder class in the Ledger app; vendor opcode carries APDU. iOS gates: `NSCameraUsageDescription` + `requestControlAuthorization`.
- **A4. USB-MIDI — PARKED.** Write a MIDI class; APDUs as SysEx (`F0 7D … F7`). No entitlement needed on iOS.
- **A5. HID keyboard (SDK already has `usbd_ledger_hid_kbd`) — PARKED.** Ledger types addresses/signatures into any text field incl. Safari. Back-channel: Caps/Num/Scroll-lock LED reports, or build the tx on-device (account chains).
- **A6. Mass storage — PARKED.** Fake FAT, request/response files; fight iOS caching (`F_NOCACHE`, media-change).
- **A7. USB Ethernet + tiny IP stack (uIP) on the Ledger — PARKED.** Ledger becomes an HTTP server; S Plus RAM makes it plausible; iOS ECM/NCM reliability questionable.
- **A8. USB Audio class — WILD.** PCM as byte pipe (isochronous endpoints may not be supported by the SE↔MCU proxy).
- **A9. Impersonate a game controller (VID/PID override → DualSense/Xbox) — WILD.** Inputs out; rumble/light bar back; Safari Gamepad API too.
- **A10. VID/PID impersonation of an allow-listed device** (e.g. a known-good CCID reader or YubiKey IDs) — tool for A1 if iOS is picky.
- **A11. "Transport-only" Ledger app that lib-calls the official ETH app (`os_lib_call`) — WEAK.** Would keep the official ETH binary untouched, but the library-call interface (swap: CHECK_ADDRESS / SIGN_TRANSACTION / GET_PRINTABLE_AMOUNT) isn't a general APDU passthrough, and the bridge app would itself be unsigned.

## B. Bridge box (USB host to the Ledger; something iOS speaks to the phone)

- **B1. BLE "fake Nano X" — PARKED (strongest zero-extra-app option).**
  - 2026-11-08: the **same-iPhone** variant (our app as peripheral, wallet as central on one phone) is **WEAK**: a phone almost certainly doesn't see its own advertisements [K/?]. Pending a one-hour test, optional since D25 (full chain judged ~1–2% likely). The second-device variant is unaffected.
  - Spec: see PROTOCOLS §4. Starting code: `fake_nano_x.py` (bless) — replace canned `apdu()` with a real HID exchange via `ledgerblue`.
  - Hosts: Pi Zero 2 W (OTG host + BlueZ); ESP32-S3 (USB host + NimBLE, battery); nRF52840 + MAX3421E; Android phone (UsbManager + BluetoothGattServer — OpenLedger proves the BLE half); **an old iPhone/iPad using A1 (CCID) + `CBPeripheralManager`** re-advertising the Nano X service.
  - Consumers: Ledger Live iOS, MetaMask Mobile, other Nano-X-over-BT wallets, web dApps in **Bluefy** via `hw-transport-web-ble`.
  - Model mismatch mitigations: Stax/Flex UUIDs; self-built Ledger Live.
  - DIY Nano X: glue ESP32-S3 + LiPo onto the Ledger.
- **B2. Network bridges — PARKED.**
  - Ledger Live dev build + HTTP proxy (laptop running `hw-http-proxy-devserver`, Pi, or ESP32-S3 serving `POST {apduHex}` directly).
  - Links: home Wi-Fi, iPhone Personal Hotspot, bridge-as-AP, iOS 26 Wi-Fi Aware P2P (Android bridge).
  - Safari dApps: real TLS cert for a LAN hostname (DNS-01) to avoid mixed-content blocking; or relay through the internet.
  - Remote signing with Ledger at home + relay (buttons still need a finger — or a servo).
- **B3. Wired protocol-translator dongle — FALLBACK #1.**
  - Boards: Adafruit Feather RP2040 USB Host, Teensy 4.1, STM32F7/H7, any MCU + MAX3421E, all via TinyUSB dual-role. Powered from the iPhone's USB-C.
  - Phone-side class: **CCID** (stock Ledger apps, same iOS code as A1, Ledger stays genuine) > MIDI (most iOS-certain) > PTP / ECM-NCM / MSC / Audio / keyboard.
  - Linux variant: board with gadget + host ports (Pi 4/5, Radxa Zero 3W, Orange Pi Zero 2W): vsmartcard USB CCID emulator (GadgetFS) → pcscd/vpcd → Python vicc card forwarding to `ledgerblue`.
- **B4. iPhone as USB device (bridge hosts both; e.g. Pi + hub + battery) — PARKED.**
  - PeerTalk-style: iOS app listens on TCP; bridge connects through usbmux (libimobiledevice) after trust pairing.
  - Personal Hotspot over USB (Linux `ipheth`) gives an IP link.
- **B5. NFC — PARKED.** Bridge emulates ISO 14443-4 card (PN53x via vsmartcard pcsc-relay, PN7150, ST25R3916, nRF52 NFCT type-4, Android HCE/ACardEmulator); iPhone uses CoreNFC ISO7816 (AID in Info.plist) or iOS 26 `createNFCSlot`. Tap-to-sign; mind CoreNFC session timeouts.
- **B6. QR air-gap relay — PARKED.** SeedSigner-style box (Pi Zero + camera + screen) relays UR/PSBT or ERC-4527 requests to the Ledger, shows signature as QR. Existing iOS wallet support (BlueWallet/Nunchuk PSBT, MetaMask QR hardware wallet). No iOS code.
- **B7. Sound — WILD/PARKED.** ggwave data-over-sound (works in Safari); HiJack-style headphone-jack modem on old iPhones or via 3.5 mm adapters.
- **B8. MFi — PARKED.** Redpark-style MFi serial cable + MCU; or salvaged MFi auth coprocessor + open-source iAP2 stack → External Accessory session over Lightning / USB-C / Bluetooth Classic.

## C. Give the iPhone raw USB

- **C1. Jailbreak — PARKED.** libusb/IOKit with LiveView's entitlements; claim Ledger's WebUSB vendor interface (no kernel driver owns it) or use IOHIDManager. Dopamine: 15.0–17.3.1 all devices; A13-and-older on 17.4–18.7.1 / 26.0–26.0.1; palera1n on A11-and-older. Bonus: tweak that hooks Ledger Live's BLE module and reroutes to USB.
- **C2. TrollStore — PARKED.** Arbitrary entitlements without jailbreak; iOS 14.0b2–16.6.1, 16.7 RC, 17.0. Buy a used iPhone on old firmware as a dedicated test device. Stock Ledger apps, all chains. Never shippable.
- **C3. iPad detour — PARKED.** DriverKit/HIDDriverKit on M-series iPads (request entitlements from Apple); iPad then acts as B1 peripheral for the iPhone.
- **C4. Policy — PARKED.** EU DMA interoperability request for USB/HID access (Wi-Fi Aware reached iOS 26 via DMA).
- **C5. Debug ports (jailbroken) — WILD.** Lightning DCSD/Tamarin UART; iPhone 15+ USB-C ACE3 vendor-defined messages exposing UART on SBU pins; serial as data pipe.

## D. Phone-side software layer (what consumes the new transport)

- **D1. Own minimal app — ACTIVE** (probe → address → sign).
- **D2. Fork Ledger Live Mobile — NEXT after the DMK iOS module (D25) (2026-11-08: now via an iOS module in DMK `rn-hid`, which Ledger Live already registers on iOS; see WALLET_INTEGRATION.md).** Add a `ccid` module via `registerTransportModule` (Swift native module exposing `transmit(hex)` + JS Transport, ~150 lines); also un-gate `httpdebug`. Cost is the RN monorepo build/sign. Upstream PR = "Nano S Plus on iOS" for every user.
- **D3. Fork / upstream MetaMask Mobile — LATER (2026-11-08: lowest priority; single-factory DMK bridge, flag-gated, non-OSS license).**
- **D3b. Fork Rabby Mobile or Rainbow — LATER (2026-11-08: first third-party targets; Rabby's `getTransport` seam is smallest, Rainbow is GPL-3.0).** Same transport swap.
- **D4. Inject into official Ledger Live / MetaMask IPA — LATER/WILD.** Dylib swizzles CoreBluetooth to present a virtual "Nano X" whose GATT traffic goes to the real Ledger via CCID; re-sign and sideload. No source fork. Needs decrypted IPA; personal use only; model-mismatch caveat as B1.
- **D5. Expose our app to dApps — LATER.** WalletConnect wallet (dApps connect to our app), or Safari Web Extension injecting an EIP-1193 provider (MetaMask-extension-like in Safari).
  - 2026-11-08: **WalletConnect wallet → optional side quest** (best no-mod route, but off the upstream-first critical path, D25). Safari extension → PARKED: CryptoTokenKit in the extension's native handler is unknown, and it only reaches dApps.
- **D6. App Clip — LATER/?** Launch from NFC sticker/QR without full install; unknown if CryptoTokenKit + entitlement allowed.
- **D7. Develop against Speculos** (Ledger emulator) before touching hardware.
- **D8. Upstream `ENABLE_USB_CCID = 1` into official Ledger apps — LATER.** Likely objection: desktop side effects (Windows smart-card PnP pop-ups, macOS probing a new reader every time the app opens). POC data answers it.

## E. Wild / low-bandwidth channels (completeness)

Screen flicker → photodiode; LED → iPhone camera; coil → magnetometer; HDMI/DP out (Lightning Digital AV / USB-C DP alt mode) → capture card as phone→bridge channel; AirDrop via OpenDrop (needs AWDL-capable Wi-Fi with monitor mode); HomeKit accessory with custom characteristic (ESP32 HomeKit SDK); Apple Find My network ("Send My", Positive Security 2021); Bluetooth keyboard typing + Caps-lock back-channel; Thread/Matter (no raw access); CarPlay head-unit emulation (MFi); robot finger for remote button presses.

## Non-goals / baselines (for completeness)

- Buy a Nano X / Flex / Stax and restore the seed — the boring baseline; doesn't answer the question.
- WalletConnect from iPhone dApps to Ledger Live **Desktop** (computer does USB) — works today, but needs the computer.

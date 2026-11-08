# Research findings

Everything learned in the founding research session (2026-11-04), organized by topic.
Read this before re-researching anything — most questions have already been asked once.

**Confidence tags** (used throughout `docs/`):

| Tag | Meaning |
|---|---|
| **[V]** | Verified this session by reading the primary source (code, official doc, file contents) |
| **[S]** | From web-search summaries / secondary sources — not read in full; treat as likely, not certain |
| **[K]** | Prior knowledge of the researcher, not re-verified this session |
| **[?]** | Unknown / open question — needs an experiment or more research |

Full URLs are in [`SOURCES.md`](SOURCES.md); GitHub prior art and the raw search log are in [`PRIOR_ART.md`](PRIOR_ART.md).

---

## 1. The core constraint: why a USB-only Ledger "doesn't work" on iPhone

- **No generic USB/HID access for third-party iOS apps.**
  - Apple DTS on the developer forums, asked about USBDriverKit on iPhone: **"Not on iOS."** DriverKit exists only on macOS and iPadOS (M-series iPads, WWDC22 "Bring your driver to iPad with DriverKit"). [S]
  - Apple DTS's suggestion for custom USB hardware on iPhone: make the hardware work with **iOS's built-in USB Ethernet driver**. [S] (forum thread 802640)
  - The External Accessory framework (the official accessory channel) requires an **MFi**-licensed accessory with Apple's authentication chip. [S]
- **No change found in iOS 26 or iOS 27** (iOS 27 shipped Sept 2026). Searched specifically; absence of evidence, not proof. [S]
  - iOS 26 did add things relevant to *other* branches: the **Wi-Fi Aware** framework (peer-to-peer Wi-Fi, pitched for accessories) [S], EU-only accessory features (AccessoryLiveActivities in iOS 26.5, AirPods-style pairing) [S], and `TKSmartCardSlotManager.createNFCSlot(message:)` (see §2.1). [V]
  - **CoreHID** (Apple's HID framework, WWDC24) is macOS 15+; no evidence it exists on iOS. [S/K]
- **Safari / WebKit has none of:** WebUSB, WebHID, Web Serial, Web MIDI, Web NFC, Web Bluetooth. [K]
  - **Bluefy** is a third-party iOS browser that implements Web Bluetooth. [K]
  - EU alternative browser engines don't help: there is still no OS-level USB API underneath. [K]
- **Ledger's own answer** is Bluetooth: Nano X, Stax, Flex. [S] Ledger Live Mobile in production registers only BLE (plus Android-only USB) transports. [V] (`registerTransports.ts`, §4)

**Key reframe that unlocked the project:** iOS has no *generic* USB API, but it gives apps raw request/response access to several **standard USB device classes**. Ledger apps choose their own USB descriptors. So the question becomes: *which iOS-supported class can carry Ledger APDUs?*

---

## 2. USB device classes iOS exposes to apps (candidate tunnels)

| USB class | iOS API | Status for us | Evidence |
|---|---|---|---|
| **CCID smart card** | CryptoTokenKit `TKSmartCardSlotManager` → `TKSmartCard.transmit` (iOS 16+) | **Primary route.** Raw APDUs in and out | [V] shipping iOS apps, [S] Apple deployment guide |
| **PTP camera** | ImageCaptureCore `ICCameraDevice.requestSendPTPCommand` | Works with vendor opcodes behind two authorization gates | [V] iOS camera-tether apps |
| **FIDO / U2F security key** | Safari WebAuthn, `SFSafariViewController`, `ASWebAuthenticationSession`, AuthenticationServices security-key APIs | USB-C keys work on iPhone 15+. The Ledger APDU tunnel through U2F is **gone** in the current SDK (§3.5) | [S] Yubico compat table |
| **MIDI** | CoreMIDI (SysEx carries arbitrary 7-bit data) | Very likely reliable; no entitlement | [K] |
| **USB Ethernet (CDC-ECM/NCM)** | Plain sockets, even Safari | Detected but reportedly flaky | [S] |
| **USB Audio** | AVAudioSession | Raw PCM as a byte pipe | [K] |
| **Mass storage** | Files app / document picker (iOS 13+) | Request/response files; caching issues | [K] |
| **HID keyboard** | Text input, `UIKey` | One-way typing; LED reports as a back-channel | [K] |
| **Game controllers** | GameController framework, Safari Gamepad API | Inputs carry data out; rumble/light carry data back | [K] |
| **UVC camera** | AVFoundation external cameras | iPadOS 17+; iPhone support unknown | [K/?] |
| Generic HID / vendor / CDC-ACM serial | — | **No API** without MFi or a jailbreak | [S/K] |

### 2.1 CCID (smart card) — details

- **Built in since iOS 16.** iOS 16 added support for CCID-compliant readers and PIV cards. [S] (Apple deployment guide "Use a smart card on iPhone and iPad"; Twocanoes "iOS 16 Includes Smart Card Reader Support")
- **Reader compatibility varies** with power draw, adapter, the specific reader and the iOS device. [S] (Twocanoes)
- **API surface,** as used in shipping code (`damonto/sigmo` `LocalSmartCard.swift`): [V]
  - `TKSmartCardSlotManager.default` (optional; nil when not permitted)
  - `.slotNames: [String]`, observable via KVO (`observe(\.slotNames)`) for plug/unplug
  - `slotNamed(_:) -> TKSmartCardSlot?`, `slot.state` (`.validCard` when a card is present), observable
  - `slot.makeSmartCard() -> TKSmartCard?`
  - `card.beginSession()`, `card.transmit(Data) -> Data` (async variants on iOS 16+), `card.endSession()`
- **Production use on iPhone:**
  - The refineid project lists "Contact / PC-SC reader — macOS, iPadOS, **iOS (USB-C)**" as a production feature on iPhone. Its iPhone proxy reaches a card via NFC or "an attached physical CCID reader (**Lightning or USB-C**)". [V] (`refineid-apple/Documentation/card-transports.md`)
  - The same doc: **iOS 26 added `TKSmartCardSlotManager.createNFCSlot(message:)` and `TKSmartCardTokenRegistrationManager`.** [V]
  - iOS projects using `TKSmartCardSlotManager`: `damonto/sigmo` (eSIM tool), `iebb/NekokoLPA2` and `nfcim/ccid` (Flutter CCID plugins with iOS code), `kitknox/rootshell` (YubiKey SSH), `mondaylabsltd/vela-wallet` (`SmartCardCtapCeremony.swift` — CTAP over smart card in a wallet), `MAGICGrants/wallet-core` (`SecurityKeyOperations.swift`), `norsehorse-dev/PGPonyCore` (`USBSmartCardTransport.swift`, OpenPGP over USB-C via YubiKit). [V] (code search)
- **Entitlement `com.apple.security.smartcard` — sources conflict.** [S]
  - **Yubico iOS SDK README** [V]: "To support YubiKeys connected via the USB-C port on a device running iOS 16 or higher, you need to add the `com.apple.security.smartcard` entitlement… this connection only support the Smart card based applications on the YubiKey and does not support U2F, FIDO2 or OTP."
  - **Apple's entitlement page** says without it, `TKSmartCardSlotManager.default` is nil; but the page lists macOS availability only. [S]
  - **Apple DTS (Quinn), forum thread 683127:** the entitlement is only needed on macOS. [S]
  - **Another forum thread:** the entitlement alone still left the manager nil on iOS, with a "connection invalidated" error from `ctkd.slot-client`. A 2026 post: the manager initialized on iPadOS with only this entitlement. [S]
  - **Shipping iOS projects with it in their `.entitlements`:** MAGICGrants/skylight-wallet, MAGICGrants/spice-wallet, iebb/NekokoLPA, AkinoKaede/hibiki, mondaylabsltd/vela-wallet, cyrinux/ichor. [V] (code search hits)
  - **Unknown: can a free (Personal Team) Apple ID sign this entitlement?** [?] Test it; fall back to a paid account.
  - Expo's apple-targets "smart-card" skill doc says token *extensions* need no special entitlement on iOS beyond the extension sandbox; it also claims "Requires USB-C or NFC reader. Lightning via MFi adapters." [V that the doc says this; secondary source]
- **Timeouts:** YubiKit's default smart-card command timeout is **10 s** (`YKFSmartCardInterfaceDefaultTimeout`); PGPony raised it to 30 s, and 180 s for key generation. [V] (PGPony comments) Relevant because Ledger signing waits for button presses. Raw `TKSmartCard` timeout behavior is unknown. [?]
- **Other PGPony notes** [V]: YubiKit handles `61xx` GET RESPONSE chaining itself. A USB session is persistent and can exist before the user asks for anything. It can be unplugged mid-APDU (model it as an abrupt disconnect, not a timeout). There is no system UI on the USB transport, unlike the NFC sheet.

### 2.2 PTP / ImageCaptureCore — details

- **Availability:** `ICCameraDevice.requestSendPTPCommand(_:outData:completion:)`; Apple's docs list **iOS 15.2** for one variant. [S] Older forum report (iOS 13.6): error **-21249 = `ICReturnPTPNotAuthorizedToSendCommand`**. [S] (thread 656878)
- **Two undocumented app-side gates** [V] (`zackpollard/fuji-cull` `ios/FujiCull/ICCTransport.swift` header comments):
  1. `NSCameraUsageDescription` in Info.plist.
  2. `ICDeviceBrowser.requestControlAuthorization(completion:)` — "distinct from the contents authorization… Miss either and commands are dropped silently — no callback, no error."
  - Contents authorization is granted implicitly with USB access. Check `browser.responds(to:)` first, because the simulator stub throws.
- **Opening a session triggers ImageCaptureCore's own content enumeration,** which head-of-line blocks commands (~150 s on a 24.6k-file card). [V] A fake PTP device with **empty storage** should avoid that delay. [K/?]
- **Other iOS apps using raw PTP:** `sohtamei/CrCmd.DPCC.ios` (Sony), `jongan69/expo-sony-camera`, `nangman98/liveshoot`, `jaminxx-aha/ZPill`, `Th0rgal/fuji-bridge` (macOS). [V] (code search)

### 2.3 FIDO / WebAuthn

- **Yubico compatibility table:** iPhone 15 and newer (USB-C, NFC) work with Safari, `SFSafariViewController` and `ASWebAuthenticationSession`. **Not WKWebView.** [S]
- **Safari has supported NFC/USB/Lightning FIDO2 keys since iOS 13.3.** [S] U2F-era keys (YubiKey 4/NEO) are listed as working, which suggests CTAP1 is handled — not confirmed from Apple. [S]
- Each WebAuthn call shows a **system sheet** and needs a user gesture. [K]

### 2.4 USB Ethernet

- **ESP32 forum reports** (page not readable — bot check): a USB-NCM device showed up as Ethernet on iOS but had problems; ECM detected better but didn't survive iOS suspend/resume. [S, unverified]
- **Apple DTS** points custom hardware at iOS's built-in USB Ethernet driver. [S]
- Raspberry Pi gadget-mode Ethernet with USB-C iPads is a well-known setup. [K] Not verified on iPhone. [?]

---

## 3. Ledger device facts

### 3.1 Models, support status, sideloading

- **Nano S (original):**
  - Ledger's Spring 2025 update ended new apps, feature submissions and app updates on the Nano S; the stated cause is memory (320 KB). The device still works. [S] (The Block, Blockworks)
- **Nano S Plus — the user's device:** still fully supported. [S]
  - USB-C. [K]
  - Target ID `0x33100004`, `@ledgerhq/devices` mask `0x33100000`. [K]
- **Sideloading** (loading apps not signed by Ledger) is possible **only on Nano S and Nano S Plus**; not on Nano X, Stax or Flex. [S] (Ledger developer docs)
  - You enter the PIN for each unsigned app install. [S]
  - Opening an unsigned app shows a "not genuine" warning. [K]
- **Rechecked 2026-11-04:** `LedgerHQ/app-ethereum` is public, Apache-2.0, default branch `master`, and lists `nanos+`. Ledger's VS Code extension docs offer "Load app on device" and say sideloading doesn't work on Nano X. [S] A community Nano S Plus guide describes "Allow unsafe manager" and "unverified source" prompts, and checking the on-device hash against `app.sha256`. [S]
- **Custom developer CA** (`python3 -m ledgerblue.setupCustomCA`) avoids PIN re-entry, **but a device with a custom CA fails the Ledger Genuine Check**, which Ledger Live requires to install apps. **Do not install a custom CA.** [S]
- **Tooling:**
  - Build: Ledger's app-builder Docker image (`ghcr.io/ledgerhq/ledger-app-builder/ledger-app-dev-tools`), building with `BOLOS_SDK=$NANOSP_SDK` for the Nano S Plus. [K]
  - Load: `ledgerblue` / `make load` or `ledgerctl`. [K] Check the current Ledger docs before use.
- **Speculos** is Ledger's device emulator: run apps on a PC and talk APDUs over HTTP/TCP. Useful for developing the iOS side without hardware. [V] (Speculos docs exist; `hw-transport-node-speculos`)
- `apex_p` appears as a target in current app manifests (a newer Ledger device). [V]

### 3.2 The USB stack lives in the app, not the OS

**This is the most important device-side fact.** On Nano devices the USB descriptors and class drivers are compiled into each app from the SDK. Whatever app is open decides how the Ledger looks over USB. [V]

**Legacy SDK** (branch `API_LEVEL_LNS`, used for the Nano S), `lib_stusb_impl/usbd_impl.c`: [V]

- **IDs:** VID `0x2C97`. PIDs: Blue `0x0000`; Nano S `0x1000` (legacy `0x0001`); HW2 `0x3000` (legacy `0x0003`); Nano X `0x4000` (legacy `0x0004`).
- **Optional interfaces:** U2F, CCID and WebUSB, gated by `HAVE_IO_U2F`, `HAVE_USB_CLASS_CCID` and `HAVE_WEBUSB`.
- **Power:** configuration descriptor `bmAttributes 0xC0` (bus powered), `MaxPower 0x32` (**100 mA**).
- **CCID interface + class descriptor:**
  - Interface: `bInterfaceClass 0x0B`, subclass 0, protocol 0, 2 endpoints (bulk).
  - `bcdCCID 0x0110`, `bMaxSlotIndex 0`, `bVoltageSupport 0x03`.
  - `dwProtocols 0x00000001` (T=0 only).
  - `dwDefaultClock = dwMaximumClock = 3600 kHz`, `dwDataRate = dwMaxDataRate = 9677 bps`.
  - `dwMaxIFSD 0`.
  - **`dwFeatures 0x000206BA`.** Decoded: `0x2` automatic parameters from the ATR, `0x8` automatic voltage, `0x10` automatic clock, `0x20` automatic baud, `0x80` automatic PPS, `0x200` NAD, `0x400` automatic IFSD, **`0x20000` short-APDU-level exchange**. A commented-out alternative in the source uses an `EXCHANGE_LEVEL_FEATURE` macro.
- **Legacy app flags for CCID:**
  - `DEFINES += HAVE_USB_CLASS_CCID`, plus the standard `HAVE_IO_USB HAVE_L4_USBLIB IO_USB_MAX_ENDPOINTS=6 IO_HID_EP_LENGTH=64 HAVE_USB_APDU`. [V] (bytecoin app Makefile)
  - Legacy apps that enabled CCID: bytecoin, oxen, exohood, hycon, a monero fork. [V] (code search)
- **APDUs that arrive over CCID go through the normal `io_exchange` path.** The reply goes out via `io_usb_ccid_reply()` (`case APDU_USB_CCID`). [V] (`src/os_io_seproxyhal.c`)
- **Default APDUs** are handled by the SDK for **any** app, regardless of transport, unless `HAVE_BOLOS_NO_DEFAULT_APDU` is set: [V]
  - CLA `0xB0`: INS `0x01` GET_VERSION (app name and version), `0x02` GET_SEED_COOKIE, `0x57` STACK_CONSUMPTION, `0xA7` APP_EXIT.
  - **`B0 01 00 00` is therefore a universal hello-world.**

**Current SDK** (`master`, used for the Nano S Plus): [V]

- **New USB stack:** `lib_stusb/src/usbd_ledger.c` with classes `usbd_ledger_hid`, `usbd_ledger_hid_kbd` (keyboard), `usbd_ledger_hid_u2f`, `usbd_ledger_webusb`, **`usbd_ledger_ccid`**, `usbd_ledger_cdc` (serial).
- **Class mask by define:** `HAVE_USB_HIDKBD`, `HAVE_IO_U2F`, **`HAVE_CCID_USB`**, `HAVE_WEBUSB`, `HAVE_CDCUSB`.
- **An app can override VID/PID:** `usbd_ledger_init_data.vid/.pid`, falling back to the Ledger defaults. A Ledger app can therefore impersonate a reader iOS is known to accept. [V that the fields exist; how an app sets them: ?]
- **`Makefile.standard_app`:**
  - `ENABLE_USB_CCID = 1` → `DEFINES += HAVE_CCID_USB`, adds `lib_ccid` and `lib_stusb_impl`.
  - **Standard USB is on by default:** `HAVE_IO_USB HAVE_L4_USBLIB IO_USB_MAX_ENDPOINTS=6 HAVE_USB_APDU`, plus **WebUSB and U2F**, unless `DISABLE_STANDARD_USB`, `DISABLE_STANDARD_WEBUSB` or `DISABLE_STANDARD_U2F` is set.
  - `DEBUG_OVER_USB` adds a CDC serial port for PRINTF; on Nano S Plus it also drops WebUSB, and U2F unless the app defines `HAVE_IO_U2F` itself.
  - `DISABLE_STANDARD_APP_DEFINES` turns all of these off.

### 3.3 What the official apps expose over USB

| App | Interfaces when open | Usable from an iOS app? |
|---|---|---|
| **Ethereum** (`LedgerHQ/app-ethereum`, `develop`) | HID + WebUSB + U2F (SDK defaults; nothing disabled in its Makefile); **no CCID** | **No.** HID and WebUSB have no iOS API. U2F is only reachable via the system WebAuthn ceremony, and the app rejects those messages (§3.5) |
| **OpenPGP** (`LedgerHQ/app-openpgp`) | **CCID** (`ENABLE_USB_CCID = 1`), WebUSB disabled; devices `nanox`, `nanos+`, `stax`, `flex`, `apex_p` | **Yes, probably.** It's the zero-build smoke test. It holds PGP keys, not ETH accounts |

Ethereum app Makefile notes [V]: `ENABLE_BLUETOOTH = 1`, `ENABLE_SWAP = 1`, NBGL QR code, PKI, dynamic allocation, address book. Chain config `makefile_conf/chain/ethereum.mk`:

```make
COIN_TYPE = 60
PATH_APP_LOAD_PARAMS += "44'/$(COIN_TYPE)'" "45'"
PATH_APP_LOAD_PARAMS += "12381/3600"       # ETH2 BLS keys
CURVE_APP_LOAD_PARAMS += bls12381g1
APPNAME = "Ethereum"
```

**Correction (2026-11-04): the 0→1 change is probably three lines, not one** (§3.8). Add `ENABLE_USB_CCID = 1`, `DISABLE_STANDARD_WEBUSB = 1` and likely `DISABLE_OS_IO_STACK_USE = 1`. HID stays, so it should still work with Ledger Live on a Mac, but WebUSB goes away.

### 3.4 Same account regardless of which app binary (reasoning + verification)

- **One device-wide root.**
  - BIP39 turns the 24 words (+ optional passphrase) into a 512-bit seed; BIP32 turns that into the master key + chain code; BIP44 paths derive children.
  - The phrase and the master key live in the Ledger OS inside the secure element; apps never see them. [K]
- **Apps only ask the OS to derive.** An app calls something like `os_derive_bip32_no_throw(curve, path, …)`. The derivation takes **no app identity as input**: same curve + same path = same key. [K]
- **The OS enforces per-app path/curve allowlists** declared at install (`PATH_APP_LOAD_PARAMS`, `CURVE_APP_LOAD_PARAMS`). Out-of-policy requests return an **error, never a different key**. [K + V for the ETH app's params]
- **Empirical proof of app/device independence:** restoring the same 24 words on another Ledger or in any BIP39 wallet reproduces the same addresses. [K]
- **What does change the account:**
  - A BIP39 passphrase (it changes the seed itself).
  - A different path.
    - Ledger Live: `m/44'/60'/x'/0/0`.
    - MetaMask: `m/44'/60'/0'/0/x`.
    - Both agree on account 1 = `m/44'/60'/0'/0/0`.
  - A different curve or changed address code.
- **Non-account per-device / per-app keys:** the device attestation key (Genuine Check) and app-scoped secrets (SLIP-21, OpenPGP keys) — still derived from the root, but on separate paths.
- **Verification test** (it's the Phase 2 done-criterion): compare the address at `m/44'/60'/0'/0/0` from the official app (Ledger Live on the Mac) with the one from the rebuilt app (iPhone). Both are displayed on the Ledger screen.

### 3.5 The U2F APDU tunnel — history and current status

- **Historical mechanism** (`@ledgerhq/hw-transport-webauthn`, read from the `machinomy/ledgerjs` fork): [V]
  - `navigator.credentials.get({publicKey: {challenge: zeros(32), allowCredentials: [{type: "public-key", id: wrapApdu(apdu, scrambleKey)}]}})`
  - The reply is read from `response.signature`.
  - `wrapApdu` XORs the APDU with the scramble key: `"BTC"` (Bitcoin), `"B0L0S"` (dashboard), `"w0w"` (Ethereum).
  - It required apps built with `HAVE_IO_U2F` and `U2F_PROXY_MAGIC`.
  - ~100 legacy app Makefiles define `U2F_PROXY_MAGIC`: app-monero, app-xrp, Algorand, Cardano, Tezos, Waves, Hedera, Avalanche, Ark, ICX, Nervos, Tron… [V] (code search)
- **Current SDK: the tunnel is gone.** [V]
  - `lib_u2f/src/u2f_transport.c` (306 lines) is only CTAPHID framing.
  - `usbd_ledger_hid_u2f.c` passes a CTAPHID **MSG** payload to the app as a raw APDU (`OS_IO_PACKET_TYPE_USB_U2F_HID_APDU`) and CBOR as `…_HID_CBOR`.
  - No `U2F_PROXY_MAGIC` anywhere in `ledger-secure-sdk` or `app-ethereum`.
  - Consequence: WebAuthn sends a U2F_AUTHENTICATE APDU (CLA `00`, INS `02`) or CTAP2 CBOR, and the Ethereum app rejects it as an unknown command. **The stock app can't be reached through WebAuthn.**
  - A custom Ledger app could implement its own tunnel; parked (see `IDEAS.md`).

### 3.6 The Security Key app is not the same thing as this project (2026-11-04)

Prompted by reports that a stock Nano S Plus can act like a YubiKey. The reports are basically right, but they describe a different app and a different job.

- **What it is:** Ledger's official `LedgerHQ/app-security-key`, a separate installable app that implements U2F and CTAP2 (FIDO2). Devices include `nanos+`. [V] (`README.md`, `ledger_app.toml`)
- **Keys:** `CURVE_APP_LOAD_PARAMS = secp256r1`; paths `5722689'` and `5262163'` only. [V] (`Makefile`) The Ethereum app uses secp256k1 at `44'/60'`, so this app's OS allowlist excludes the ETH keys and it cannot produce an Ethereum account signature. [V for params; conclusion is reasoning]
- **Protocol:** answers FIDO authentication requests only. The reachable iOS path is the system WebAuthn sheet (§2.3), which yields a FIDO assertion, not arbitrary APDUs. The old tunnel is gone (§3.5).
- **Limits:** discoverable/resident credentials are disabled, so sites needing a true passwordless passkey won't work; the credential ID must be supplied. [V] (`README.md`)
- **On iPhone:** no report found of it working or failing on a USB-C iPhone. Yubico's compatibility table says USB-C FIDO keys work in Safari, `SFSafariViewController` and `ASWebAuthenticationSession` on iPhone 15+, but only lists YubiKeys. [S] Treat Ledger + iPhone FIDO as unverified.
- **Possible side route, not investigated:** a FIDO key could control a smart-contract account that verifies P-256 signatures. That would be a new account rather than the user's Ledger ETH account, and it doesn't meet the 0→1 definition. [K]

### 3.7 Current-SDK CCID behavior, read from source (2026-11-04)

- **Same app path:** `usbd_ledger_ccid.c` passes the `PC_to_RDR_XfrBlock` payload up as `OS_IO_PACKET_TYPE_USB_CCID_APDU`. The APDU is handed to the app without any card logic. [V]
- **"Card" is always present:** `card_inserted = 1` at init, and the ATR is just `3B 00`. [V] (`ccid_cmd.c`) How iOS treats so minimal an ATR is unknown. [?]
- **Limits:** T=0, short-APDU exchange, `dwMaxCCIDMessageLength` 271 (261 + 10). [V] Matches the ETH app's streaming of transactions in chunks of at most 255 bytes. [V] (`app-ethereum/doc/apdu.md`)
- **No time extensions:** `CCID_SLOT_STATUS_CMD_TIME_EXTENSION_REQUESTED` is defined in `ccid_types.h`, and GitHub code search finds it nowhere else in the SDK. No WTX code in `ccid_cmd.c`, `ccid_transport.c` or `usbd_ledger_ccid.c`. [V] While waiting for a button press, the device is silent on CCID. This makes assumption A4 a concrete risk for signing.
- **Large-response bug noted by Ledger:** the OpenPGP README reports a 246-byte T=0 response causing a host timeout, fixed by shrinking it to about 224 bytes. [V] ETH get-address (~109 bytes incl. SW) and signatures (65 + SW) are well below that. Long responses are worth watching.

### 3.8 `LedgerHQ/app-openpgp` source review (2026-11-04, `master` at `f3614ff`, app 3.1.0)

**What it is:** OpenPGP card spec 3.3 implementation. RSA up to 4096, ECDSA on secp256r1/secp256k1, EdDSA on Ed25519, ECDH on secp256r1/secp256k1/curve25519. Three key slots with sig, dec, aut and AES keys. Devices include `nanos+`. Developer-mode only by Ledger's choice (issue #145). [V]

**USB facts that affect us** [V]
- **WebUSB and CCID share endpoints** `0x83`/`0x03` (`usbd_ledger_webusb.c`, `usbd_ledger_ccid.c`). The app's Web UI README calls this a collision, and the app sets `DISABLE_STANDARD_WEBUSB = 1`. The ETH app leaves WebUSB on, so `ENABLE_USB_CCID = 1` alone would collide.
- **`DISABLE_OS_IO_STACK_USE = 1`** is set here. Otherwise `Makefile.standard_app` defines `USE_OS_IO_STACK`, and the OS's USB stack is used. OpenPGP was the only `ENABLE_USB_CCID = 1` Makefile found by code search, so CCID very likely needs this flag. Inferred, not tested. [S]
- U2F is also disabled here (`DISABLE_STANDARD_U2F = 1`), but its endpoints (`0x81`/`0x01`) don't collide, so it's probably optional.
- **HID stays alive beside CCID.** The app's Python tools and Web UI use HID, so a Mac can use HID and iPhone CCID with the same build.
- **USB PID doesn't change per app.** Nano S+ is `0x5000` (docs, issue #115, observed in E1a). Check the interface class (`0x0B`), not the PID, to tell if CCID is up.

**Host side** [V]
- Docs recommend macOS's bundled IFD CCID driver if the Ledger misbehaves with Apple's driver (`useIFDCCID`). This Mac's IFD list includes "Ledger Nano S Plus", and the setting is not enabled, so Apple's driver is the default.
- iOS has no such switch as far as we know. [?] So a pass on Apple's Mac driver predicts iOS better than a pass on IFD. If only IFD works, treat that as a warning.
- History: a firmware bug returned ATR length 0 for `3B 00` (`LudovicRousseau/PCSC#237`, issues #126/#127). The current SDK sends length 2. The docs show `pcsc_scan` reading `ATR: 3B 00`.

**Protocol behavior** [V]
- SELECT with the 6-byte AID `D27600012401` returns `9000`.
- `gpg_dispatch` accepts only CLA `00` and `EF`, but `B0 01` still works because the SDK answers default APDUs before the app sees them (`os_io_legacy.c`; the app doesn't set `HAVE_BOLOS_NO_DEFAULT_APDU`).
- Responses are split at 254 bytes including SW, with `61xx` + GET RESPONSE. Any other command drops the rest. Commands are short APDUs (255 bytes of data) with CLA `10` chaining. No extended APDUs. I/O buffer is 1512 bytes.
- **Silent waits:** `sw = 0` becomes `IO_ASYNCH_REPLY`, and the reply is sent only after the on-device choice. No time-extension code in the app. New commands during a wait are refused (`ui_pending`, plus the SDK's reply-pending latch).

**Safe button-wait test with the official app:** on a fresh install PIN mode is **Confirm only**, so `EF20008100` (VERIFY PW1 via pinpad CLA) shows "Confirm PIN / User 81", then replies `9000` (Yes) or `6985` (No). It's sent as a plain `XfrBlock`, like an ETH confirm. It needs no PIN value and uses no try counter. A pass only shows the session PIN flag set. This tests A4 before any custom build. gpg's normal PIN flow may go through a different CCID path, so gpg working doesn't prove this. [V code; untested on hardware]

**Limits** [V]
- Keys and settings are wiped on every app or OS update. Seed mode is on at startup, so seeded keys can be regenerated if the same parameters are used.
- Host-entered PIN mode isn't supported via pinpad flow; factory PINs are `123456` / `12345678`. "Trust" mode is dangerous and shouldn't be used.
- Slot changes aren't signaled to the host, and restores through HID require reopening the app.
- Reported Nano S+ problems: freeze when the screensaver starts before PIN lock on firmware 1.4.0 (#132), and a restore that blanked the device (#160). Long or near-limit responses have caused host timeouts (#135).
- Docs have no iOS content, and code search found no iOS mention. No evidence either way that iOS works.

**Can it sign for Ethereum?** Not for the user's account.
- `PATH_APP_LOAD_PARAMS = "2152157255'"` (`0x80475047'`), so `44'/60'` is off limits to the OS derivation call. Same seed, different keys.
- It *can* make an unrelated secp256k1 key and sign a raw 32-byte digest with PSO:CDS (`r||s`, `gpg_sign`). A host could wrap that into a transaction for a new address, working out the recovery ID and low-s itself. But the screen shows only "Signature", never the transaction, so it's **blind signing**. It's a possible demo only, doesn't meet D1, and is unsuitable for real funds. Untested.

---

## 4. Ledger Live Mobile internals

Source: `LedgerHQ/ledger-live`, branch `develop`, `apps/ledger-live-mobile`.

### 4.1 Transport registration

`src/services/registerTransports.ts` [V]:

- `"hid"` → `DeviceManagementKitHIDTransport` (only for USB-compatible device IDs; in practice Android OTG).
- `"speculos"` → only when `Config.DETOX` (e2e tests).
- **`"httpdebug"` → only `if (__DEV__)`.** Code comment: "Gated on __DEV__ so production builds don't expose an `open` path that would accept arbitrary URLs." A build-time `Config.DEVICE_PROXY_URL` enables auto-discovery, with `FALLBACK_DEVICE_MODEL_ID` (default `nanoX`) and `FALLBACK_DEVICE_WIRED`.
- `"ble"` is the fallback; it keeps the raw ID.
- **Takeaway: transports are pluggable via `registerTransportModule({ id, open, disconnect, discovery? })`.** A `ccid` module slots in here.

### 4.2 Hidden debug menu (production builds)

- `src/screens/Settings/index.tsx` [V]: tap **"Powered by Ledger"** at the bottom of Settings **7 times**. The counter must exceed 6; it resets after 2 s without a tap. Then **Debug** appears, unless `Config.FORCE_DEBUG_VISIBLE` or `__DEV__` already shows it.
- Debug → **Connectivity** → **"HTTP Transport — Configure how LLM sees a proxy device"**, plus a "Command sender" for raw APDUs to a selected device. [V]

### 4.3 The HTTP-proxy device

`DebugHttpTransport.tsx` [V]:

- Model buttons: `nanoX`, `nanoSP`, `stax`, `europa` (Flex).
- An IP field (`port` default **8435**) and a name field.
- It adds a known device with ID `httpdebug|ws://IP:PORT`.
- **In production the screen exists, but the transport behind it isn't registered (§4.1), so it can't connect.** It needs a self-built dev build.

**Wire protocol** (`libs/live-dmk-mobile/src/transport/HttpProxyDmkTransport.ts` + `DeviceManagementKitHTTPProxyTransport.ts`): [V]

- `normalizeUrl`: `ws://` → `http://`, `wss://` → `https://`.
- **APDU:** `POST <url>`, `Content-Type: application/json`, body `{"apduHex":"e0010000…"}`. Reply: `{"data":"<hex response incl. SW>"}`, or `{"error":…}`. The SW is the last 2 bytes, and the reply must be at least 2 bytes long.
- **Model:** `GET <url>/metadata` → `{"deviceModelId":"nanoS" | "nanoSP" | "nanoX" | …}` (optional; older proxies lack it). This lets a bridge report its true model honestly.
- The connected device is reported with `type: "USB"`.
- A failed HTTP request is retryable; it doesn't signal a disconnect.
- **Server implementation:** `hw-http-proxy-devserver` (express + ws + `@ledgerhq/hw-transport-node-hid`, with record/replay via `hw-transport-mocker`). [V] (`machinomy/ledgerjs` fork)

### 4.4 Implications for spoofing a Nano X over Bluetooth

These are reasoning, not tested:

- Ledger Live infers the model from the BLE service UUID (Nano X). The device then reports Nano S Plus firmware and target ID.
- Possible fallout: firmware-update prompts, the wrong app catalog in My Ledger, model-specific checks.
- Mitigations:
  - Try the Stax/Flex UUIDs.
  - Use a self-built Ledger Live.
  - Use MetaMask, which is likely less strict.

---

## 5. Ledger Bluetooth protocol (Nano X emulation)

Sources: `IronicDeGawd/EthOnline2026-Amulet/tools/fake-ledger/fake_nano_x.py` [V] and `blockchain-dev-tools/open-ledger-app/docs/reference/ble.md` [V]. Byte layouts are in [`PROTOCOLS.md`](PROTOCOLS.md).

- **Nano X GATT:**
  - Service `13d63400-2c97-0004-0000-4c6564676572`.
  - Notify (device → host) `…-0001-…`.
  - Write (host → device) `…-0002-…`. [V]
  - Write-without-response `…-0003-…`. [K]
- **Other models' services:** Stax `13d63400-2c97-6004-…`, Flex `13d63400-2c97-3004-…`. [K] There is **no Nano S / Nano S Plus BLE identity.**
- **Framing:** `tag | seq u16 BE | (seq 0 only: total len u16 BE) | payload`, **with no `0x0101` channel prefix** (unlike USB HID). [V]
  - APDU tag `0x05`. At 20-byte fragments: first frame 15 payload bytes, then 17. [V]
  - Other tags in the fake: `0x00` version, `0x01` init, `0x02` echo, **`0x08` MTU query** (reply carries the MTU byte), `0x0E` error. [V]
- **Limits of `fake_nano_x.py`:**
  - It implements only notify + write and can't rehearse pairing/bonding.
  - It answers GET VERSION, ECHO, MTU and ETH `E0 02` / `E0 04` with canned bytes.
  - Built on Python **`bless`** (cross-platform BLE peripheral). [V]
- **The real Nano X uses LE Secure Connections pairing** with a passkey on the device. [K] An emulator without encrypted characteristics won't trigger pairing. Whether wallets mind is unknown. [?]
- **iOS wallets that support the Nano X over Bluetooth** — possible consumers of a fake: Ledger Live, MetaMask Mobile, others; web dApps in Bluefy via `@ledgerhq/hw-transport-web-ble`. [K] **Nobody has verified host-wallet compatibility with an emulator.** OpenLedger's matrix is explicitly "Unverified". [V]

---

## 6. Jailbreak, TrollStore, sideloading

### 6.1 Version coverage (palera1n official docs, read directly) [V]

- **Dopamine:** all devices on iOS/iPadOS **15.0–17.3.1**; **A13 and earlier** on **17.4–18.7.1** and **26.0–26.0.1**.
- **TrollStore** install methods:
  - TrollRestore: 15.8.7–15.8.8 / 16.7 RC (20H18) / 17.0 / A8(X) 15.7.2–15.8.6
  - TrollInstallerX: 16.0–16.6.1 / A9(X)+ 15.7–15.8.6 / A9(X)–A11 15.5–15.6.1
  - TrollHelperOTA: 15.0–15.4.1 / A12+ 15.5–15.6.1
  - TrollInstallerMDC: A8(X) 15.5–15.7.1
- **Overall TrollStore range:** iOS 14.0 beta 2 – 16.6.1, 16.7 RC (20H18), 17.0. Fixed in 17.0.1+. [S/K] Bugs used: CoreTrust CVE-2022-26766 and CVE-2023-41991. [K]
- **palera1n:** checkm8-based, A11 and older. [S]
- **Third-party sites conflict** about iOS 18 and 26 coverage; trust palera1n's docs. One October 2026 site says there's no public jailbreak for iOS 17–27 on XS/XR and newer. [S]

### 6.2 What TrollStore is [K]

- A permanent IPA installer by opa334 that exploits CoreTrust so fake-signed apps are treated as system-signed.
- Installs never expire, and apps can carry **arbitrary entitlements, including private ones**.
- Not a jailbreak: no kernel patching or tweak injection.
- You can't downgrade to get it, because Apple stops signing old iOS versions. You need a phone that was never updated past a vulnerable version.
- Treat such a phone as a dedicated, offline-from-updates test device (old iOS = unpatched holes).

### 6.3 Raw USB on a jailbroken iPhone — proven

- `danylokos/LiveView` plus blog post "0x05" [V]: iPhone 7 Plus, **iOS 14.2**, jailbroken, driving a Svbony UVC camera via **libusb 1.0.24** + libuvc + libjpeg, static arm64 builds.
- **Entitlements:**
  - `com.apple.security.exception.iokit-user-client-class` = [`AppleUSBHostDeviceUserClient`, `AppleUSBHostInterfaceUserClient`]
  - `com.apple.system.diagnostics.iokit-properties` = true
  - The repo's `LiveView.entitlements` also has `com.apple.security.device.usb`, the app sandbox and `files.user-selected.read-only`.
  - The app is fake-signed on the jailbroken device.
- **Build:** IOKit headers copied from the macOS SDK (with `kIOUSBDeviceClassName` changed to `IOUSBHostDevice`).
- **Power:** **Lightning to USB 3 Camera Adapter with external power is required.** Unpowered adapters show "The connected device requires too much power" (roughly a 100 mA limit). The iPhone's controller runs at USB 2.0 speed.
- **For the Ledger:** claim the **WebUSB vendor interface** (class 0xFF; no kernel driver owns it). Official apps enable WebUSB by default. Alternative: `IOHIDManager`, which needs an `IOHIDLibUserClient` user-client entitlement. [K]
- The same entitlements are applicable via TrollStore without a jailbreak, on supported iOS. [K]

### 6.4 Sideloading without a jailbreak — distribution, not permissions [K]

- **Ways in:**
  - Xcode + Apple ID. Free: 7-day expiry, max 3 apps. Paid ($99/yr): 1 year. Developer Mode required since iOS 16.
  - AltStore / SideStore: re-sign with your Apple ID cert.
  - EU alternative app marketplaces (iOS 17.4+) and web distribution (17.5+): still Apple-notarized.
  - Enterprise/leaked-cert signing services: gray area, constantly revoked.
- **Hard limit:** iOS (AMFI) checks entitlements against an Apple-signed provisioning profile. **Private entitlements (raw USB user clients) can't be obtained by any developer account**, so the app fails to install or is killed at launch.
- **Sideloaded "crazy stuff"** — emulators, JIT via debugger attach, tweak-injected IPAs — all runs inside the normal sandbox. Only CoreTrust bugs (TrollStore) or a jailbreak bypass this.
- **Where sideloading helps us:**
  - Installing our probe app.
  - Distributing later without App Store review.
  - **Injecting a dylib into a decrypted, re-signed Ledger Live or MetaMask IPA** that swizzles CoreBluetooth to present a virtual "Nano X" backed by CCID USB. See `IDEAS.md`.

---

## 7. Bridge hardware building blocks

- **TinyUSB dual-role** (USB host and device at once) [V]
  - Examples: `examples/dual/host_hid_to_device_cdc`, `host_info_to_device_cdc`, `dynamic_switch`.
  - Supported: **RP2040** (host via PIO-USB), **MAX3421** (SPI USB-host chip next to any MCU), **STM32F4/F7/H7**, CH32V20X, RA6M5, i.MX RT1060/1064 EVK, MCB1800 (LPC18xx).
  - The README's device side is CDC; swapping in MIDI, CCID or NCM is the work.
- **Adafruit Feather RP2040 with USB Type A Host:** a ready RP2040 + PIO-USB host board. [K]
- **ESP32-S3:** native USB OTG (host *or* device, one at a time) + BLE + Wi-Fi in one chip; ESP-IDF USB Host HID driver + NimBLE. [K] `finger563/esp-usb-ble-hid` is ESP32-S3 BLE central → USB *device* (the opposite direction; reference only). [V]
- **Teensy 4.1:** separate USB host port (USBHost_t36) + device port with built-in MIDI/Audio/MTP modes. [K]
- **Raspberry Pi:**
  - Pi Zero 2 W: one OTG port (host to the Ledger) + BLE/Wi-Fi.
  - Pi 4/5, Radxa Zero 3W, Orange Pi Zero 2W: a gadget-capable port **and** a host port, so they can be a USB device to the iPhone and a host to the Ledger. [K]
- **`frankmorgner/vsmartcard`** [V], components:
  - **Virtual Smart Card**: `vicc` (Python virtual cards) + `vpcd` (virtual PC/SC reader).
  - **Remote Smart Card Reader** (Android).
  - **Android Smart Card Emulator** (ACardEmulator, HCE).
  - **PC/SC Relay** (contactless card emulation via libnfc/PN53x → PC/SC).
  - **USB CCID Emulator** (Linux GadgetFS).
  - So a Linux CCID-gadget bridge, or an NFC relay bridge, is mostly assembly.
- **Android phone as bridge:**
  - Has USB host (Ledger Live Android does OTG) and BLE peripheral mode.
  - `blockchain-dev-tools/open-ledger-app` proves an Android phone can impersonate a Nano X over BLE. [V]
  - HCE works for NFC bridging. [K]

---

## 8. Context: how other hardware wallets reach iOS [K]

- **Non-Bluetooth wallets on iOS use NFC or QR:**
  - NFC: Keycard, Satochip, Tangem, Coldcard via NFC.
  - QR: Keystone, Passport, SeedSigner, Jade QR mode.
- **Several vendors added Bluetooth specifically for iOS:** Jade, BitBox02 Nova, Trezor Safe 7.
- **QR-signer support in iOS wallets:**
  - BlueWallet and Nunchuk handle PSBTs.
  - MetaMask Mobile has a "QR hardware wallet" mode (Keystone/ERC-4527 UR format).
  - This underlies the QR-relay-box idea.
- No vendor ships a USB-only device that works with iOS. Searches found **no prior attempt** at Ledger + CryptoTokenKit, Ledger + PTP/MIDI, or ESP32/RP2040 Ledger bridges ([`PRIOR_ART.md`](PRIOR_ART.md)).

---

## 9. Open research questions

| # | Question | How to answer |
|---|---|---|
| Q1 | Does iOS's CCID driver enumerate the Ledger's CCID interface (composite with HID/WebUSB)? | Phase 1 experiment |
| Q2 | Is `com.apple.security.smartcard` required on iOS? Can a free Apple ID sign it? | Build/install with and without it |
| Q3 | Does `TKSmartCard.transmit` time out while waiting for a Ledger button press? The SDK sends no time extensions (§3.7), so the host's timeout decides | Get-address with on-device confirmation, wait 30 s and longer; if it fails, try adding time extensions in our build |
| Q4 | Does iOS reshape APDUs (T=0 case-4 Le handling, `61xx`/`6Cxx`)? | Send case-4 APDUs with and without Le |
| Q5 | Does iOS probe the "card" (e.g. a PIV SELECT) on insertion, or hold sessions? | Log every APDU the Ledger app receives |
| Q6 | Does it work over Lightning + the powered USB 3 Camera Adapter? | Test if a Lightning iPhone is available |
| Q7 | Will Ledger Live / MetaMask accept a Nano S Plus posing as a Nano X over BLE? | BLE bridge experiment |
| Q8 | Can an App Clip use CryptoTokenKit + the smartcard entitlement? | Small experiment / docs |
| Q9 | How does a current-SDK app set the VID/PID override (`usbd_ledger_init_data`)? | Read the SDK |
| Q10 | Would Ledger accept `ENABLE_USB_CCID = 1` in official apps? Desktop side effects: Windows smart-card driver pop-ups, macOS probing | Test on Windows/macOS; ask Ledger |
| Q11 | Does Ledger Live overwrite a sideloaded "Ethereum" app during updates? | Observe |

---

## 10. Wallet integration research (2026-11-08)

Full report, per-wallet map and search log: [`WALLET_INTEGRATION.md`](WALLET_INTEGRATION.md). Key findings:

- **DMK is Ledger's current connection library; legacy RN transports are deprecated.** `@ledgerhq/react-native-hw-transport-ble` → "Use @ledgerhq/device-transport-kit-react-native-ble"; `@ledgerhq/react-native-hid` → "Use …-react-native-hid". `@ledgerhq/hw-transport` now lives in `LedgerHQ/ts-libs`. Ledger's native Swift/Kotlin BLE SDKs are archived. [V] (npm metadata, GitHub)
- **DMK `rn-hid` is Android-only but built for an iOS module.** `RNHidTransportFactory.ts`: `isSupported = Platform.OS === "android"`. `NativeModuleWrapper.ts` comments that it exists for "the (future) iOS native module". The native module `LDMKTransportHIDModule` receives raw APDUs as base64; HID framing is done natively. So a Swift CryptoTokenKit module only has to call `transmit`. [V] (`device-sdk-ts@44ea470`)
- **Ledger Live Mobile already adds `RNHidTransportFactory` on iOS** (`libs/live-dmk-mobile/src/hooks/useDeviceManagementKit.tsx`), and `SelectDevice2/index.tsx` lists HID devices with no platform check. Gating left: `NOT_SUPPORTED_DEVICES_IOS = [nanoS, nanoSP]` in `screens/Onboarding/steps/deviceSelection.tsx`, plus an iOS special case in `TranslatedError.tsx`. [V] (`ledger-live@8baa24b`)
- **MetaMask Mobile:** DMK path behind a flag that defaults off. `new LedgerDmkBridge({ transportFactory: RNBleTransportFactory })` takes a single factory (`keyrings.ts:98`; `MetaMask/accounts` `ledger-dmk-bridge.ts`). The QR-hardware scanner is camera-only (vision-camera, no photo import found). The license is source-available, not open source. [V]
- **Rabby Mobile:** `LedgerKeyring` takes `getTransport` + `transportType: 'ble' | 'hid'`; the app passes `TransportBLE.open` (`getKeyringParams.ts`). It's the cleanest seam for a CCID transport. The repo has no license. [V]
- **Rainbow:** GPL-3.0; legacy `TransportBLE.open(deviceId)` in 3 places. [V]
- **SDK `master` defines `CCID_SLOT_STATUS_CMD_TIME_EXTENSION_REQUESTED = 0x80` but never uses it** (`lib_ccid/include/ccid_types.h:70`). Our time-extension patch is new. [V] (`ledger-secure-sdk@4247a63`)
- **Ledger contribution policy:** Ledger Live accepts "bug fixes and invited contributions only"; DMK is "mostly accepting bugfix contributions" and requires signed commits; SDK and app-ethereum have only PR templates. No CLA found. [V]
- **No existing Ledger issue or PR mentions CCID on iOS, smart-card mode for ETH, or time extensions** (GitHub issue search, 0 hits). The only related public item: app-security-key #21, where a Nano S Plus works as a FIDO key on an iPhone over OTG. [V titles]
- **Same-phone BLE loopback (our app as a fake Nano X to other apps on the same iPhone):** no source found either way. Prior knowledge says a phone doesn't receive its own advertisements. [K/?] Needs a one-hour test.
- **CryptoTokenKit inside a Safari Web Extension's native handler:** unknown. [?]
- **Dashboard has no CCID**, so app management, Genuine Check and firmware can't work over iPhone USB in any wallet. Only open CCID apps are reachable. [V from PLAN/E1d behavior + §3.3]

## Added 2026-11-08 (Robinhood Chain network parameters)

- **Robinhood Chain mainnet** (Arbitrum Orbit L2 settling to Ethereum, ETH gas token, public launch 2026-07-01): chain ID **4663** (`0x1237`). [V] verified by curl `eth_chainId` on the official RPC this session.
- Official RPC `https://rpc.mainnet.chain.robinhood.com` answers without an API key (curl `eth_chainId` → `0x1237`). [V]
- Official explorer is Blockscout at `https://robinhoodchain.blockscout.com` (HTTP 200 with a browser UA; blocks curl's default UA with 403). [V]
- PublicNode has no Robinhood Chain endpoint (`https://robinhood-chain-rpc.publicnode.com` doesn't resolve) — first built-in chain that can't use PublicNode. [V]
- A testnet exists, chain ID 46630; not added. [S]

## DMK iOS module toolchain notes (2026-11-08)

- [V] `device-sdk-ts` (`44ea4703`) uses pnpm 10.34.9 (`packageManager`) and Node ≥24, has no `.nvmrc`, and pins React Native 0.76.6. `apps/mobile` already depends on `rn-hid` and adds `RNHidTransportFactory`, so it's a ready harness. Its Gemfile.lock pins CocoaPods 1.16.2 on Ruby 3.3.
- [V] Homebrew CocoaPods 1.17.0 on Ruby 4.0 failed `pod install` once with `ArgumentError - path name contains null byte` in `Pathname#realdirpath`, then passed on the next run. This matches the open CocoaPods issues #12798 and #12866 (pnpm symlinks, Ruby ≥3.4, intermittent). Downgrading to Ruby 3.2/3.3 is the reported fix.
- [V] Xcode 27.2 rejects the pod `RNSVG-RNSVGFilters`, whose deployment target is 12.4 (supported range 15.0–27.2). Passing `IPHONEOS_DEPLOYMENT_TARGET=15.1` to `xcodebuild` fixes it without editing the sample.
- [V] A Swift `RCTEventEmitter` subclass with `RCT_EXTERN_MODULE` builds under RN 0.76's default New Architecture (interop layer), with `install_modules_dependencies(s)` and `min_ios_version_supported` in the podspec. The CryptoTokenKit APIs used compiled against the 15.1 deployment target with no availability errors.

- [V] Ledger Live mobile (`8baa24be`, RN 0.81.6, pnpm 12.15.0, deployment target 16.4): its postinstall runs `bundle exec pod install`, which fails on this Mac (system Ruby 2.6). Run Homebrew `pod install` by hand instead; the Podfile already carries Ledger's fix for the null-byte bug. Workspace libs must be built first (`pnpm build:llm:deps`), or the app build fails on `@ledgerhq/native-ui/lib` fonts.
- [V] Xcode 27.2: the generated `DatadogSDKReactNative-Swift.h` (`@datadog/mobile-react-native` 3.7.0) uses `RCTPromiseResolveBlock` without importing React, so its `.mm` files fail. The fix is a Podfile `-include React/RCTBridgeModule.h` scoped to that target.
- [V] If you edit `Podfile.lock` after `pod install` (e.g. to restore the `COCOAPODS:` pin), copy it over `Pods/Manifest.lock`, or the build fails with "sandbox is not in sync".
- [V] iOS 27 SDK: apps without a UIScene life cycle fail to launch ("UIScene life cycle is required for apps built with this SDK", from UIKitCore in the system log). Stock React Native templates (RCTAppDelegate's window in `didFinishLaunching`) are affected.
- [V] Ledger Live's `deviceOnboarding` feature flag (which gates the new ConnectNewDevice funnel) defaults to `enabled: false`, so a fresh install uses the older PairNew → `ConnectDevice` (SelectDevice2 + manager action) path.

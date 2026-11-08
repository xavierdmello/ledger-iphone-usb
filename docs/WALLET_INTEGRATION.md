# Getting USB-Ledger-on-iPhone into real wallets

Research report, 2026-11-08. Scope: the user's questions 1–5 (no-mod routes, Ledger connection libraries, per-wallet map, upstream to Ledger, recommended sequence). Nothing was posted, opened or sent anywhere.

**Tags:** [V] verified from primary source this session (file read at the commit below) · [S] secondary/search summary · [K] prior knowledge, not re-verified · [?] unknown, needs an experiment.

**Snapshots read** (shallow, blobless clones in the session scratchpad, never in this repo):

| Repo | Commit | Date |
|---|---|---|
| `LedgerHQ/device-sdk-ts` (DMK) | `44ea470` | 2026-11-06 |
| `LedgerHQ/ledger-live` | `8baa24b` | 2026-11-06 |
| `LedgerHQ/ledger-secure-sdk` | `4247a63` | 2026-11-04 |
| `MetaMask/metamask-mobile` | `bb6ce31` (v8.21.0) | 2026-11-08 |
| `rainbow-me/rainbow` | `2101aaf` (2.0.48-1) | 2026-11-07 |
| `RabbyHub/rabby-mobile` (via GitHub API) | `c8bd2f5` | 2026-11-06 |
| `MetaMask/accounts` `ledger-dmk-bridge.ts` (via GitHub API) | default branch | 2026-11-08 |

---

## TL;DR

1. **There is no route that puts this Ledger inside an unmodified existing iOS wallet on the same phone.** The candidate, our app posing as a Nano X over BLE on the same iPhone, almost certainly fails because a phone doesn't receive its own BLE advertisements. No primary source says so either way, so it's worth a one-hour experiment before dropping it. QR signing needs a second screen and camera. A Safari extension would only reach dApps, which our browser already does. **WalletConnect with our app as the wallet** is the best route that needs nobody else's code: it reaches every WalletConnect dApp, plus Safe and similar smart wallets that accept an external EOA signer.
2. **One transport covers most of the market.** Ledger's current library is the Device Management Kit (DMK, `LedgerHQ/device-sdk-ts`, Apache-2.0). Its React Native USB transport, `@ledgerhq/device-transport-kit-react-native-hid`, is Android-only today. Its JS layer already sits behind a platform-neutral `NativeModuleWrapper` interface whose comment anticipates a "(future) iOS native module" [V]. A Swift module that implements that interface over CryptoTokenKit, plus flipping `isSupported` for iOS, gives a USB transport to every React Native wallet on DMK. That's Ledger Live Mobile today and MetaMask Mobile behind a flag. The legacy `@ledgerhq/hw-transport-*` packages are deprecated [V], so the transport belongs in DMK.
3. **Ledger Live Mobile is closest to working already.** On iOS it registers `RNHidTransportFactory` and lists HID-discovered devices in the device picker with no platform check [V]. With an iOS module in that package, a Ledger Live fork needs only a dependency bump and removal of one onboarding block (`NOT_SUPPORTED_DEVICES_IOS`). The hard limit is that **the Ledger dashboard has no CCID interface**, so My Ledger, app installs, Genuine Check and firmware updates can't work over this link. Only flows that run while a CCID-enabled app is open will.
4. **The gate is Ledger's official apps, not the wallets.** Until Ledger ships `ENABLE_USB_CCID = 1` (and the time-extension SDK fix) in its signed Ethereum app, every user must sideload a "not genuine" build, which is only possible on the Nano S/S Plus. Ledger already ships a signed CCID app for every device, OpenPGP, which is a useful precedent. Ledger Live and DMK both accept only bug fixes and invited features [V], so **open with an issue and the demo first, not a feature PR**.
5. **Sequence, upstream-first** (§5, user decision 2026-11-08, D25): build the DMK iOS CCID module → Ledger Live Mobile fork as the demo → polish the SDK time-extension PR (a bug fix) and the app-ethereum CCID PR → one demo issue to Ledger, with the user's approval → wallet forks (Rabby or Rainbow, then MetaMask). WalletConnect and the same-phone BLE test are optional side quests, off the critical path.

---

## 1. No-mod routes (existing wallets, no code changes in them)

| Route | Same iPhone only? | Reaches existing wallets? | Verdict |
|---|---|---|---|
| Our app as a BLE peripheral posing as a Nano X | Needs loopback BLE | Would reach Ledger Live, MetaMask, Rainbow, Rabby and Coinbase Wallet (all BLE on iOS) | **Almost certainly no** [K/?]. One-hour test to close it |
| Same idea on a second iPhone/iPad as the bridge | No (2 devices) | Same list | **Plausible**, untested. Two devices, so it's a gadget, not a product |
| QR air-gap (ERC-4527 / Keystone UR) | Camera can't read its own screen | MetaMask, Rabby (Keystone flows) | **No on one phone** [V for MetaMask's camera-only scanner]. Works with a second screen |
| WalletConnect, our app as the wallet | Yes | dApps and dApp-style wallets (Safe etc.), **not** other wallet apps | **Yes, best no-mod route** [K] |
| Safari Web Extension provider | Yes | Safari dApps only | **[?]** CryptoTokenKit inside the extension's native handler is unproven. Low value: our dApp browser already covers this |
| Ledger Live hidden "HTTP transport" debug menu | Yes | Ledger Live only | **No.** The transport is registered only `if (__DEV__)` [V] |

### 1.1 Our app as a fake Nano X over BLE, same iPhone

- **The idea:** our app talks CCID to the Ledger and re-advertises the Nano X GATT service (`13d63400-2c97-0004-…`, RESEARCH §5) via `CBPeripheralManager`. Wallets scan with `CBCentralManager` and connect.
- **Why it almost certainly fails:** a BLE controller doesn't report its own advertisements, and CoreBluetooth has no documented local loopback between a device's own central and peripheral roles. [K] Two searches for an Apple statement or forum thread on same-device discovery found nothing either way (search log S3, S4). [S: absence]
- **More blockers if it did work:**
  1. Backgrounded, an iOS peripheral moves 128-bit service UUIDs to the "overflow area", which only iOS centrals filtering for that UUID see, and only while those centrals are in the foreground. [K] Our app would be in the background while the wallet is in front.
  2. Ledger Live expects LE Secure Connections pairing with a device-side passkey. Pairing a phone with itself isn't a thing. [K]
  3. The model mismatch (S Plus firmware behind a Nano X UUID; RESEARCH §4.4).
- **Close it cheaply:** one test app with a peripheral advertising a made-up service and a central scanning for it (or two apps). Log whether `didDiscover` ever fires. If it never fires, mark IDEAS B1-same-device as dead for good. **Not yet run; optional since D25.**
- **The background chain, if loopback passed:** our app would need the `bluetooth-peripheral` background mode to keep advertising (iOS moves the service ID to the overflow area, visible only to foreground centrals scanning for that ID). iOS wakes the app briefly for each write [K]. Whether CryptoTokenKit works from the background [?], and whether iOS lets the app wait 10–60 s for a button press [?], are the open steps. Staged odds are in §5.
- **The two-device variant** (IDEAS B1, "old iPhone/iPad using A1 + `CBPeripheralManager`") is unaffected and remains the only no-mod route into Ledger Live, MetaMask, Rainbow and Coinbase Wallet. The bridge app has to stay in the foreground on the second device.

### 1.2 QR / air-gapped signer flows

- **MetaMask Mobile:** the QR-hardware flow (`app/components/UI/QRHardware/AnimatedQRScanner.tsx`) uses `react-native-vision-camera` with animated multi-part UR codes. No image-picker or photo import appears in `UI/QRHardware` or `Views/QRScanner`. [V] Nothing else reads a code from the same phone's screen.
- **Same phone:** the camera can't see the screen it's on, and a screenshot import isn't offered. **Not viable on one device.** [V for MetaMask; Rabby's Keystone flow not inspected [?]]
- **With a second device** it works: our app on an iPad or second phone with the Ledger plugged in shows `crypto-hdkey` / `eth-signature` URs. The Ethereum app's `E002` with chain code gives the xpub needed for `crypto-hdkey`. [K] That's a lot of UR plumbing for a two-device setup.

### 1.3 WalletConnect with our app as the wallet

- Our app becomes a WalletConnect v2 wallet (Reown WalletKit, Swift SDK `reown-com/reown-swift`). [K] Any WalletConnect dApp, including Safari pages on the same phone (deep link or copied `wc:` URI), sends requests that our app signs on the Ledger over USB.
- **What it reaches without anyone's code:** every WalletConnect dApp, plus **smart-account wallets that accept an external EOA signer over WalletConnect**, such as Safe{Wallet} in the browser with the Ledger as an owner. [K]
- **What it doesn't reach:** other wallet *apps* (MetaMask, Coinbase Wallet…) don't consume a WalletConnect "signer". It's still our app.
- **Caveats:** iOS suspends a backgrounded app, so a signing request arriving while the user is in Safari needs our app foregrounded (a deep link back is the normal pattern). [K] It needs a Reown project ID.
- **Verdict:** highest-value no-mod step, entirely in our control. It complements the EIP-6963 browser (D22).

### 1.4 Safari Web Extension provider

- A Safari Web Extension on iOS ships with a native `SafariWebExtensionHandler` app extension, reached via `browser.runtime.sendNativeMessage`. [S]
- **Unknown [?]:** whether `TKSmartCardSlotManager.default` is non-nil inside that extension process. Also whether the handler lives long enough for a 30–120 s on-device review, since it handles one request and returns. The containing app can't hold the session either, because it's suspended in the background. CryptoTokenKit *token* extensions are a different mechanism, for TLS and keychain identities, not raw APDUs. [S] (Yubico blog, Apple forum 654074)
- **Verdict:** a half-day experiment, but low priority. It only serves Safari dApps, and our in-app browser plus WalletConnect already cover those.

### 1.5 Other routes checked

- **Ledger Live HTTP-proxy debug transport:** still `if (__DEV__)` only in `apps/ledger-live-mobile/src/services/registerTransports.ts`. [V] Dead for production.
- **Ledger Button / "Ledger Wallet Provider"** (`LedgerHQ/ledger-button-public`, Apache-2.0): a web-component dApp connector built on DMK web transports. [V README] Safari has no WebHID or Web Bluetooth, so it can't help on iOS.
- **IPA injection** (IDEAS D4): still possible for personal use. It's a no-source-mod route but not a no-mod one, and it can't be distributed.

---

## 2. Ledger's connection libraries

### 2.1 What exists today

| Library | Where | Status | iOS transports |
|---|---|---|---|
| **Device Management Kit (DMK)** `@ledgerhq/device-management-kit` + signer kits | `LedgerHQ/device-sdk-ts`, Apache-2.0 | **Current.** README: "available in 3 different environments (web, Android & iOS)" [V] | `device-transport-kit-react-native-ble` (iOS + Android). `…-react-native-hid` is **Android-only** [V] |
| Legacy `@ledgerhq/hw-transport` (abstract `Transport`) | moved to `LedgerHQ/ts-libs` (`libs/hw-transport`) [V via npm `repository`] | Maintained base class (6.37.0, 2026-11-06) | — |
| Legacy `@ledgerhq/react-native-hw-transport-ble` | ledger-live (removed) | **Deprecated:** "Use @ledgerhq/device-transport-kit-react-native-ble instead." [V npm] | BLE |
| Legacy `@ledgerhq/react-native-hid` | — | **Deprecated:** "Use @ledgerhq/device-transport-kit-react-native-hid instead." [V npm] | Android only |
| Native Swift/Kotlin SDKs `hw-transport-ios-ble`, `ios-ble-wrapper*`, `hw-transport-android-ble` | LedgerHQ | **Archived** 2023–2024 [V] | — |

The hw-transport packages are gone from `ledger-live/libs/ledgerjs/packages`, which now holds only `hw-app-*` and `hw-bolos`. [V] **There is no current native Swift SDK.** The only native Ledger transport code Ledger maintains is the Kotlin inside `rn-hid`. [V]

### 2.2 The pluggable interfaces

**DMK `Transport`** (`packages/device-management-kit/src/api/transport/model/Transport.ts`) [V]:

```ts
interface Transport {
  getIdentifier(): TransportIdentifier;
  isSupported(): boolean;
  startDiscovering(): Observable<TransportDiscoveredDevice>;
  stopDiscovering(): void | Promise<void>;
  listenToAvailableDevices(): Observable<TransportDiscoveredDevice[]>;
  connect({ deviceId, onDisconnect }): Promise<Either<ConnectError, TransportConnectedDevice>>;
  disconnect({ connectedDevice }): Promise<Either<DmkError, void>>;
}
type TransportFactory = (args: TransportArgs) => Transport;   // added via DeviceManagementKitBuilder.addTransport()
```

`TransportConnectedDevice` carries `sendApdu(apdu, triggersDisconnection?, abortTimeout?)`, `deviceModel`, and `type: "USB"`. [V]

**rn-hid's native seam** (`packages/transport/rn-hid/src/api/transport/NativeModuleWrapper.ts`) [V]: `startScan`, `stopScan`, `subscribeToDiscoveredDevicesEvents`, `subscribeToDeviceDisconnectedEvents`, `subscribeToTransportLogs`, `connectDevice(uid)`, `disconnectDevice(uid)`, `sendApdu(sessionId, apdu, triggersDisconnection, abortTimeout)`. The file's own comment says it exists "in case the (future) iOS native module signature is different from the Android one".

- **Bridge** (`src/api/bridge/types.ts`, `NativeTransportModule.ts`) [V]: the native module is `NativeModules["LDMKTransportHIDModule"]`. APDUs cross the bridge as **base64 of the raw APDU**; HID framing happens natively in Kotlin. Events are `DiscoveredDevices`, `DeviceDisconnected` and `TransportLog`. Results look like `{success, sessionId, ledgerDevice:{name, usbProductIdMask}}` and `{success, apdu}` / `{success:false, error:"SendApduTimeout"|…}`.
- **Gate** (`src/api/RNHidTransportFactory.ts`) [V]: `isSupported = Platform.OS === "android"`. Every other platform gets `StubNativeModuleWrapper`.
- **Model mapping** (`bridge/mapper.ts`) [V]: `deviceModelDataSource.filterDeviceModels({ usbProductId: parseInt(usbProductIdMask, 16) })`.

**Legacy `hw-transport`** (`@ledgerhq/hw-transport@6.37.0` `src/Transport.ts`) [V]: subclass `Transport`, implement `exchange(apdu: Buffer): Promise<Buffer>`, `close()`, and static `isSupported`/`list`/`listen`/`open`. Ledger Live already wraps DMK transports in this shape (`libs/live-dmk-mobile/src/transport/DeviceManagementKitHIDTransport.ts`). [V file exists]

### 2.3 What a "CCID via CryptoTokenKit" transport needs

**Recommended shape: an iOS native module for `rn-hid`**, the same `LDMKTransportHIDModule` name and contract as the Kotlin module. It isn't a new transport package. That way every DMK consumer that already does `.addTransport(RNHidTransportFactory)` gets iOS USB on a version bump, and Ledger Live is one of them.

| Piece | Implementation (Swift, ~300–400 lines + podspec) |
|---|---|
| `startScan`/`stopScan` | `TKSmartCardSlotManager.default`; KVO on `slotNames`; keep slots whose name starts with `"Ledger"` (ours reports `"Ledger Nano S+"`, EXPERIMENTS E1/E2a [V]). Emit the `DiscoveredDevices` array on every change |
| Model | Map slot name → `NativeLedgerDevice{name:"NanoSPlus", usbProductIdMask}`. **CryptoTokenKit doesn't expose VID/PID**, so use the name, or after connecting, `GET_VERSION`'s target ID. Names for Nano X/Stax/Flex readers are **[?]** |
| `connectDevice` | `slot.makeSmartCard()` → `beginSession()`; return a `sessionId` |
| `sendApdu` | base64 → `Data` → `card.transmit` on a serial queue → base64. Map errors to `SendApduTimeout` and disconnect. No framing, since CCID carries whole APDUs. Honor `abortTimeout` with a timer. Handle `61xx`/`6Cxx` if iOS doesn't (our ETH flows haven't hit it) [?] |
| Disconnect events | Slot removal, or `slot.state` leaving `.validCard`, → `DeviceDisconnected`. Leaving the app re-enumerates the reader (PLAN A6), so DMK sees a disconnect |
| JS change | `isSupported = Platform.OS === "android" \|\| Platform.OS === "ios"`, and use `DefaultNativeModuleWrapper` on iOS. Fix the README line "only compatible with Android devices" |
| Tests/demo | DMK's own RN sample app `apps/mobile` has an iOS project [V], a ready harness for the PR |

**Device-side caveats every integration inherits:**

1. **Only CCID-enabled apps are visible.** The dashboard and official apps expose HID/WebUSB/U2F only (RESEARCH §3.3, PLAN). So DMK's dashboard-level actions (OpenApp from the dashboard, ListApps, Genuine Check, install, firmware) can't run. The user opens the Ethereum app by hand, which already matches the BLE UX of most third-party wallets.
2. **Long reviews need the time-extension SDK patch** (D21). Without it iOS drops the command after ~5.1 s.
3. **Entitlement for App Store builds:** E2a showed a free account works *without* `com.apple.security.smartcard`. Yubico says it's needed. Whether App Review requires or grants it on iOS is **[?]**. Ledger Live's iOS entitlements file has no smartcard key today [V].

**Alternative if Ledger declines the `rn-hid` change:** publish the same thing as a separate package, e.g. `@<us>/device-transport-kit-react-native-ccid`, with its own `TransportIdentifier`. Any DMK wallet can then `.addTransport()` it with no Ledger involvement. Ledger Live wouldn't pick it up automatically.

---

## 3. Per-wallet map (iOS)

| Wallet | Repo / license | Ledger stack on iOS | Where USB-CCID plugs in | Effort | Contribution policy |
|---|---|---|---|---|---|
| **Ledger Wallet (Ledger Live Mobile)** | `LedgerHQ/ledger-live` `apps/ledger-live-mobile`, **MIT** [V] | DMK via `libs/live-dmk-mobile`. `useDeviceManagementKit.tsx` does `.addTransport(RNBleTransportFactory).addTransport(RNHidTransportFactory)…` **on all platforms** [V] | (1) iOS module in DMK `rn-hid` (§2.3). (2) `registerTransports.ts` already routes `usb\|…` IDs to `DeviceManagementKitHIDTransport` [V]. (3) `components/SelectDevice2/index.tsx` already prepends `hidDevices[0]` with no platform check [V]; only the "plug in" hint at L696 is Android-only. (4) Remove `NOT_SUPPORTED_DEVICES_IOS = [nanoS, nanoSP]` in `screens/Onboarding/steps/deviceSelection.tsx:61` and the iOS special case in `components/TranslatedError/TranslatedError.tsx:63` [V]. (5) Expect My Ledger, firmware and Genuine-Check screens to fail (dashboard has no CCID) | **S** once the DMK module exists. Builds are the cost (D4) | CONTRIBUTING: "**accepting bug fixes and invited contributions only.** Feature PRs that do not align with our roadmap … will be closed". Draft PR, green CI, changeset, Copilot review [V]. **No CLA found** [V: none in CONTRIBUTING or workflows] |
| **MetaMask Mobile** | `MetaMask/metamask-mobile`, **source-available, not open source** ("viewable under the below copyright", `LICENSE`) [V] | Two stacks: legacy `@ledgerhq/react-native-hw-transport-ble` + `LedgerMobileBridge`, and DMK (`LedgerDmkBridge`) behind a feature flag defaulting **off** (`selectors/featureFlagController/ledgerDmk/index.ts`, `DEFAULT_LEDGER_DMK_ENABLED = false`; build override `LEDGER_FORCE_DMK`) [V] | `app/core/Engine/wallet-init/keyrings.ts:98` `new LedgerDmkBridge({ transportFactory: RNBleTransportFactory })` takes **one** factory [V]. `LedgerDmkBridgeOptions.transportFactory` in `MetaMask/accounts` `packages/keyring-eth-ledger-bridge/src/dmk/ledger-dmk-bridge.ts` does one `.addTransport()` [V]. Needed: accept an array of factories (small PR to `MetaMask/accounts`), add `RNHidTransportFactory`, and a USB adapter beside `core/HardwareWallet/adapters/LedgerBluetoothDMKAdapter.ts`, whose availability and permission logic is BLE-specific [V] | **M** (2 repos, UI in ConnectHardware, flag-gated path) | No CONTRIBUTING at the repo root [V]. Licensing makes a fork legally awkward to distribute; PR-only |
| **Rainbow** | `rainbow-me/rainbow`, **GPL-3.0** [V] | Legacy `@ledgerhq/react-native-hw-transport-ble@6.34.1` + `hw-app-eth@6.39.0` [V] (the BLE package is deprecated) | `TransportBLE.open(deviceId)` in `src/features/hardware-wallet/utils/ledger.ts:45` and `hooks/useLedgerConnect.ts:39,89` [V]. Add a legacy-`Transport` subclass over a CCID native module, or move to DMK + `rn-hid`. Pairing UI is BLE-scan based (not inspected in detail) | **S–M** | No CONTRIBUTING; has a PR template [V]. GPL makes a public fork straightforward |
| **Rabby Mobile** | `RabbyHub/rabby-mobile`, **no license file** (GitHub `license: null`, all rights reserved) [V] | Legacy `@ledgerhq/react-native-hw-transport-ble@6.40.2` (app) and `@ledgerhq/hw-transport@6.35.2` in its own `packages/eth-keyring-ledger` (MIT) [V] | **Cleanest seam found:** `LedgerKeyring` takes `getTransport(deviceId)` and `transportType: 'ble' \| 'hid'` (default `'hid'`) [V]. App side: `apps/mobile/src/core/utils/getKeyringParams.ts:7` returns `getTransport: id => TransportBLE.open(id), transportType: 'ble'` [V]. A CCID `Transport` subclass with `transportType: 'hid'` drops in. Also touch `core/apis/ledger.ts`, `hooks/ledger/useLedgerImport.ts`, `useLedgerStatus.ts` [V paths] | **S** | Unknown process; no license means a fork can't be redistributed, PR-only |
| **Coinbase Wallet / Base app** | Closed source | Nano X over BLE [K] | — | — | Closed. Only the BLE bridge or WalletConnect-adjacent routes |
| **Trust Wallet** | App closed (`trustwallet/wallet-core` is Apache-2.0 crypto only) | No Ledger on mobile [K/?] | — | — | Closed |
| **Uniswap Wallet** | `Uniswap/interface`, GPL-3.0 | No `@ledgerhq` dependency found by code search [V weak: search index] | Would be a new feature, not a transport swap | L | — |
| **Zerion, Phantom, Exodus** | Mobile apps closed [K] | BLE where supported [K/?] | — | — | Closed |
| **Nova Wallet** (`novasamatech/nova-wallet-ios`, Apache-2.0, Swift) | native Swift BLE `LedgerDevice.swift` (PRIOR_ART §2) | Native: add a `TKSmartCard` connection beside BLE | **S** (native Swift, our code ports directly) | Polkadot-first, has EVM [K] |
| **Blockstream Green** (`Blockstream/green_ios`, GPL-3.0, Swift) | native BLE `BleLedgerConnection.swift` (PRIOR_ART §2) | Same as Nova; Bitcoin app needs its own CCID rebuild | **S–M** | Bitcoin only |

**Takeaways:**

- Ledger Live is the only wallet where the iOS work is almost entirely *inside Ledger's library*.
- Rabby and Rainbow are the easiest *third-party* RN forks.
- Native Swift wallets (Nova, Green) are the easiest code-wise, but they're off the ETH focus.
- MetaMask is the most work and the least forkable.

---

## 4. Upstream to Ledger

### 4.1 Process

- **`ledger-secure-sdk`** (Apache-2.0): no CONTRIBUTING file. The PR template has description, change-type checkboxes, and **"Auto cherry-pick in API_LEVEL"** (`TARGET_API_LEVEL: API_LEVEL_27`). Our patch is against v27.1.5, so it targets `master` plus a cherry-pick to API_LEVEL_27. [V]
- **`app-ethereum`** (Apache-2.0): same minimal PR template, no CONTRIBUTING. [V]
- **`device-sdk-ts`** (Apache-2.0): CONTRIBUTING says "mostly accepting bugfix contributions. Feature contributions are subject to review; they may be declined if they don't align with our roadmap". Fork → branch from `develop` (`feat/<desc>` is fine for forks) → changeset → lint/typecheck/prettier/tests → **signed commits required**. [V]
- **`ledger-live`** (MIT): bug fixes and **invited** contributions only. Draft PR → all checks (SonarQube, Copilot review) → ready. [V]
- **CLA:** none referenced in any of the four repos' CONTRIBUTING or PR templates, and a code search of LedgerHQ workflows for "cla" found only unrelated `claude.yml` and lint workflows. [V: absence] Ledger's bug bounty and security process is separate (not checked).

### 4.2 Existing issues, PRs and discussions (GitHub search 2026-11-08)

- **SDK:** 6 hits for "ccid", all maintenance: #1704 format, #1687 cmake, **#1162 "[io/usb/ccid]: Crashfix…" (2025-09)**, **#499 "Activate pinpad and fix CCID SC_Secure" (2024-01)**, #767, #188. **0** for "time extension" or "smartcard". [V] In SDK `master`, `CCID_SLOT_STATUS_CMD_TIME_EXTENSION_REQUESTED = 0x80` is defined in `lib_ccid/include/ccid_types.h:70` but **nothing in `lib_ccid`/`lib_stusb` uses it** [V], so our patch is genuinely new.
- **app-ethereum:** one 2017 "ccid" hit, unrelated. [V]
- **ledger-live:** 0 for "ccid". "nano s plus" + ios finds only e2e and upsell PRs, e.g. #20093 "extend banners to nano s plus and nano x". [V]
- **device-sdk-ts:** 0 for "ccid". iOS hits are BLE and RN maintenance. [V]
- **OpenPGP:** no iOS issues. "CryptoTokenKit" matches only #59 (2020, GnuPG on macOS) and #18. [V]
- **Closest public data point:** `LedgerHQ/app-security-key` **#21 (2023, closed): "NOT AN ISSUE: This also works with on Nano S Plus and an iPhone with an OTG cable."** That's FIDO over USB on iPhone, not APDUs, but it's a Ledger-repo record that the S Plus works on iPhone USB at all. [V title only]
- **Ledger statements:** none found that address iOS USB. Ledger's store page and third-party guides say the S Plus isn't iOS-compatible (PRIOR_ART §3; search S5). [S] Ledger Live code assumes it too: a comment in `TranslatedError.tsx` says "you can't nativelly connect a Nano S to an iOS device". [V]

### 4.3 What to propose, smallest first

1. **SDK: CCID time extensions.** Frame it as a bug fix: "CCID hosts (macOS, iOS) abort any command that waits more than ~5 s for user confirmation". That fits "bug fixes only". Include E1b/E2b/E7/E7b/E8 numbers. ~180 lines.
2. **app-ethereum: `ENABLE_USB_CCID = 1`, `DISABLE_STANDARD_WEBUSB = 1`, `DISABLE_OS_IO_STACK_USE = 1`.** This is a feature. The precedent is that Ledger's signed **OpenPGP** app already ships CCID on nanox, nanos+, stax, flex and apex_p (RESEARCH §3.8). Expected objections:
   - Dropping WebUSB, which Ledger's web tools use. Mitigation: ask whether CCID and WebUSB can share endpoints in the new stack. [?]
   - Windows/macOS smart-card side effects (IDEAS D8).
3. **DMK `rn-hid` iOS module (§2.3):** a feature, so issue-first.
4. **Ledger Live Mobile enablement:** invited contributions only. Ask in the issue.

---

## 5. Recommendation

**Sequence (revised 2026-11-08, user decisions D25/D26: upstream-first, no hacks on the critical path). The canonical step list now lives in [`PLAN.md`](PLAN.md) → "Adoption roadmap", which adds step 0 (demo polish + reproducible build + video) and Ambire as the first wallet target (§7).**

The goal is getting merged into Ledger and the wallets. Everything hinges on Ledger shipping CCID in its signed Ethereum app, and Ledger takes only bug fixes and invited features, so the job is to make saying yes easy: working code plus a demo.

1. **DMK iOS module.** A Swift CryptoTokenKit native module for `@ledgerhq/device-transport-kit-react-native-hid` (§2.3), tested in DMK's own `apps/mobile` sample app on the iPhone 16 Plus. It's the one piece that reaches Ledger Live and MetaMask's DMK path, so it's the highest-leverage code.
2. **Ledger Live Mobile fork as the flagship demo.** Plug in the module and remove `NOT_SUPPORTED_DEVICES_IOS`. "Nano S Plus in Ledger Wallet on iPhone over USB-C" is the strongest evidence for Ledger.
3. **Polish the two device-side PRs:**
   - the SDK time-extension fix (a bug fix, so it fits Ledger's policy), against `master` plus the API_LEVEL_27 cherry-pick, with tests;
   - the app-ethereum CCID flags, rebased on current `master`.
4. **One issue to Ledger, with the user's approval.** Put it on `ledger-secure-sdk` or `device-sdk-ts`, with the demo video and links to all three branches. Ask for an invitation for the app-ethereum flags, the DMK module and Ledger Live enablement.
5. **Wallet forks once the DMK module exists**, so each is a small diff:
   - **Rabby Mobile** (the `getTransport`/`transportType` seam, smallest diff) **or Rainbow** (GPL-3.0, so a public fork is fine). Both are on the deprecated legacy BLE transport, so each PR can also offer a migration to DMK with `rn-hid`.
   - **MetaMask last:** two repos, a flag-gated DMK path, BLE-specific adapters, and a non-OSS license.

**Optional side quests, off the critical path:**

- **WalletConnect in our app (1–2 days).** A cheap way to make our own app useful with any dApp in Safari, and with Safe-style smart wallets, in the meantime.
- **Same-phone BLE loopback test (≤1 hour, no Ledger needed).** A hack; judged ~1–2% likely to work end to end. Staged odds (judgment, not measured): A1 loopback with both apps in front fails ~85%; A2 our app in the background ~40%; B USB from a Bluetooth wake-up ~50%; C a 10–60 s button wait in the background ~60%; D wallet accepts the fake Nano X ~30% (MetaMask) to ~50% (Ledger Live). A1 is the biggest gate.

**Risks:**

| Risk | Impact | Mitigation |
|---|---|---|
| Ledger won't ship CCID in signed apps | Users must sideload "not genuine" builds; S/S Plus only; Ledger Wallet may overwrite them | Lead with the time-extension bug fix and the OpenPGP precedent. Measure desktop side effects first |
| Dashboard has no CCID | No app management or Genuine Check over iPhone USB, even in Ledger Live | Scope the ask to "sign with an open app". Firmware-level CCID is Ledger-only and closed |
| Apple App Review and the smartcard entitlement | Unknown for App Store builds | Ask for the entitlement in a TestFlight build early. Yubico-based apps ship with it |
| DMK maintainers decline the `rn-hid` iOS module | Ledger Live doesn't get it automatically | Publish a standalone `react-native-ccid` DMK transport. Third-party wallets can use it anyway |
| Reader names and behavior for Nano X/Stax/Flex over USB-C | Model mapping and enumeration untested | Test with a borrowed device, or fall back to `GET_VERSION` target ID |
| Re-enumeration on app switch, and session loss after a timeout (E1c) | Flaky UX | Handle reconnects in the module. Time extensions remove most timeouts |
| Legacy BLE packages deprecated | Rainbow and Rabby will migrate to DMK anyway | Offer the DMK migration in the same PR |

---

## 6. Search log (2026-11-08)

**Repos cloned** (shallow, blobless, sparse, scratchpad only): `LedgerHQ/device-sdk-ts`, `LedgerHQ/ledger-live` (sparse: `apps/ledger-live-mobile/src`, `CONTRIBUTING.md`), `MetaMask/metamask-mobile` (sparse: `app/core`, `UI/QRHardware`, `Views/QRScanner`, `ConnectHardware`), `rainbow-me/rainbow` (sparse: hardware-wallet code), `LedgerHQ/ledger-secure-sdk` (sparse: `lib_ccid`, `lib_stusb`). Files read via the GitHub API: `MetaMask/accounts` `ledger-dmk-bridge.ts`; Rabby `package.json`s, `LedgerKeyring.ts`, `getKeyringParams.ts`; `LedgerHQ/ts-libs` tree; `LedgerHQ/ledger-button-public` README; PR templates for SDK and app-ethereum. npm: `@ledgerhq/hw-transport@6.37.0` (unpacked `src/Transport.ts`), `react-native-hw-transport-ble`, `react-native-hid`, `device-transport-kit-react-native-hid`.

**Web searches:**

| # | Query | Result |
|---|---|---|
| S1 | CoreBluetooth app connect to peripheral advertised by another app on same iPhone | Nothing on same-device; general docs only. **Dead end** |
| S2 | Safari web extension iOS SafariWebExtensionHandler CryptoTokenKit | Yubico CTK-extension blog; Apple forum 654074 (CTK extension ≠ raw reader; `TKSmartCardTokenDriver` not on iOS); nothing on web-extension + `TKSmartCardSlotManager`. **Open** |
| S3 | Ledger Nano S Plus iPhone USB-C support Ledger statement 2026 | Only shop pages and third-party "incompatible" articles; no Ledger statement |
| S4 | "same device" CoreBluetooth discover own advertisement … (extended) | Nothing authoritative. **Dead end** |
| S5 | MetaMask Mobile QR hardware wallet scan from photo library | Keystone docs: camera↔screen only; SubWallet allows photo upload (not MetaMask) |

**GitHub searches:**

| # | Query | Result |
|---|---|---|
| G1 | LedgerHQ repo list (non-archived, then Swift/Kotlin/ObjC/Java incl. archived) | DMK, ts-libs, ledger-button-public; native iOS/Android BLE SDKs **archived** |
| G2 | code `class LedgerDmkBridge` | `MetaMask/accounts:packages/keyring-eth-ledger-bridge/src/dmk/ledger-dmk-bridge.ts` |
| G3 | code: `hw-transport repo:RabbyHub/rabby-mobile filename:package.json` | 3 hits |
| G4 | code: `ledgerhq repo:Uniswap/interface filename:package.json`, same for `BlueWallet`, `status-im/status-app` | **0** (code index may be incomplete) |
| G5 | code: `launchImageLibrary repo:MetaMask/metamask-mobile` | **0** |
| G6 | code: `ur:crypto-hdkey repo:RabbyHub/rabby-mobile`, `keystone repo:rainbow-me/rainbow` | **0** |
| G7 | code: `cla org:LedgerHQ path:.github/workflows` | Only `claude*.yml` and lint workflows. **No CLA bot** |
| G8 | issues: `repo:LedgerHQ/ledger-secure-sdk ccid` | 6 (maintenance) |
| G9 | issues: `"time extension"` / `smartcard` in ledger-secure-sdk | **0 / 0** |
| G10 | issues: `repo:LedgerHQ/app-ethereum ccid` | 1, 2017, unrelated |
| G11 | issues: `repo:LedgerHQ/ledger-live ccid` | **0** |
| G12 | issues: `repo:LedgerHQ/ledger-live "nano s plus" ios` | 14, all e2e/marketing |
| G13 | issues: `repo:LedgerHQ/device-sdk-ts ccid` | **0** |
| G14 | issues: `repo:LedgerHQ/device-sdk-ts ios` | 32, BLE/RN maintenance |
| G15 | issues: `org:LedgerHQ CryptoTokenKit` | 2, old macOS GnuPG |
| G16 | issues: `repo:LedgerHQ/app-openpgp ios` | **0** |
| G17 | issues: `org:LedgerHQ "iphone" usb` | 7, incl. app-security-key #21 (S Plus + iPhone OTG works for FIDO) |
| G18 | code: `getTransport` / `TransportBLE` in `repo:RabbyHub/rabby-mobile` | Transport seam files |

**Dead ends worth not repeating:**

- `git grep` on a blobless clone fetches blobs one by one and timed out after 2 min. Sparse-checkout first, then grep.
- macOS has no `timeout` command.
- `hw-transport*` sources are no longer in `ledger-live/libs/ledgerjs`. Look in `LedgerHQ/ts-libs` or npm tarballs.

**Not done:** the same-phone BLE experiment; the Safari-extension CryptoTokenKit experiment; Rabby's Keystone/QR code and Rainbow's pairing UI in detail; Coinbase Wallet / Phantom / Zerion Ledger support on iOS (closed, [K] only); Reddit, X and Discord for Ledger statements; Ledger developer docs on DMK transport authoring.

---

## 7. Who supports Ledger on mobile today, and who's likely to adopt iPhone USB (2026-11-08)

**Method:**
- **Open source:** GitHub code search for `package.json` files that depend on Ledger's mobile transports: legacy `@ledgerhq/react-native-hid` (Android USB, 28 hits), DMK `@ledgerhq/device-transport-kit-react-native-hid` (Android USB, 6 hits), legacy `@ledgerhq/react-native-hw-transport-ble` (~60), and DMK `…-react-native-ble` (17). The main apps' wiring files were then read.
- **Closed source:** vendors' help pages via web search.
- **Caveat:** a dependency means the code ships the transport, not necessarily that the feature is exposed in the UI. Rows marked [S] rest on help pages.

### 7.1 Support matrix

| App | Open? | iOS Bluetooth (Nano X/Stax/Flex) | Android Bluetooth | Android USB (S Plus over OTG) | Ledger library | Evidence |
|---|---|---|---|---|---|---|
| **Ledger Wallet (Ledger Live)** | MIT | ✅ | ✅ | ✅ | DMK BLE + DMK USB, both added on all platforms | [V] code; [S] Ledger support |
| **Ambire** (mobile) | GPL-3.0 (`AmbireTech/extension`, `src/mobile/…/ledgerTransportService.ts`) | ✅ likely | ✅ likely | ✅ likely | **DMK BLE + DMK USB, both added on all platforms** (L78–79) | [V] code |
| **MetaMask Mobile** | source-available | ✅ Nano X | ✅ (Android was missing at launch, per a 2024 report) | ❌ | Legacy BLE; DMK BLE behind a flag | [V] code; [S] Ledger blog |
| **Safe{Wallet} mobile** | GPL-3.0 (`apps/mobile/src/services/ledger/ledger-dmk.service.ts`) | ✅ | ✅ | ❌ | DMK BLE | [V] code |
| **Core (Avalanche)** | `ava-labs/core-mobile` | ✅ | ✅ | ❌ | DMK BLE (`LedgerService.ts`) | [V] code |
| **Rabby Mobile** | no license | ✅ | ✅ | ❌ in app (keyring supports `'hid'`) | Legacy BLE | [V] code; [S] Rabby help |
| **Rainbow** | GPL-3.0 | ✅ | ✅ | ❌ | Legacy BLE | [V] code |
| **BitPay** | MIT | ✅ | ✅ | ✅ likely (USB used in its Ledger pairing screens) | Legacy BLE + legacy USB | [V] code |
| **Yoroi** (Cardano) | Apache-2.0 | ✅ | ✅ | ✅ likely | Legacy BLE + USB | [V] deps |
| **Pera** (Algorand, RN rewrite) | Apache-2.0 | ✅ | ✅ | ✅ in code (a 2023 roadmap item asked for USB) | Legacy BLE + USB | [V] deps; [S] roadmap |
| **Helium** | Apache-2.0 | ✅ | ✅ | ✅ likely | Legacy BLE + USB | [V] deps |
| **Neon** (NEO) | GPL-3.0 | ✅ | ✅ | ✅ likely | Legacy BLE + USB | [V] deps |
| **Tonhub / Tonwhales** | no license | ? | ? | ✅ likely | Legacy USB | [V] deps |
| **Nova Wallet** | Apache-2.0 (native) | ✅ Nano X | ✅ | ✅ S/S Plus, documented "Android-only" | Native Swift/Kotlin | [S] Nova docs |
| **Keplr** | mobile app closed (extension is open) | ✅ Nano X only | ✅ Nano X only | ❌ (S/S Plus listed unsupported) | Legacy BLE | [S] Keplr help |
| **Lace** (Cardano) | Apache-2.0 | BLE dependency present | | | Legacy BLE | [V] deps |
| **Phantom** | closed | ✅ Nano X/Stax | ✅ | ❌ "doesn't currently support" cable | ? | [S] Phantom help |
| **Exodus** | closed | ✅ Nano X/Flex | ✅ | ❌ | ? | [S] exodus.com/ledger |
| **Zerion** | closed | ✅ Nano X only | ✅ | ❌ | ? | [S] Zerion help |
| **Solflare** | closed | ✅ | ✅ | ? | ? | [S] Solflare help |
| **Xverse** | closed | ✅ | ✅ | ? | ? | [S] Xverse help |
| **Coinbase Wallet / Base app** | closed | ? (no official page found) | ? | ? | ? | [?] |
| **Trust Wallet** | closed | ❌ (Ledger is extension-only; mobile "in development" per FAQ) | ❌ | ❌ | — | [S] Trust FAQ |
| **Uniswap Wallet** | GPL-3.0 | ❌ (no Ledger dependency found) | ❌ | ❌ | — | [V weak] |

**Pattern:** almost every serious mobile wallet supports a Ledger over **Bluetooth** on both platforms. **Android USB** is mostly Ledger Live plus chain-specific wallets (Cardano, Algorand, Helium, NEO, TON, Polkadot/Nova, BitPay). Among big EVM wallets, only Ledger Live and Ambire do USB at all, and Phantom explicitly doesn't.

### 7.2 Likelihood of adopting iPhone USB, given the DMK iOS module exists

| Tier | Who | Why | Work for them |
|---|---|---|---|
| **1. Nearly automatic** | Ledger Live, Ambire | They already `.addTransport(RNHidTransportFactory)` on every platform. An iOS module turns on with a version bump, though UI hints and any iOS gating need touching | Bump, plus small UI changes |
| **2. One transport away** | MetaMask (DMK path), Safe, Core | Already on DMK, Bluetooth only. Add the USB factory and a "plug in" connect path | Small–medium |
| **3. Have Android USB UX, old library** | BitPay, Yoroi, Pera, Helium, Neon, Tonhub, Nova (native) | They already have a "connect by cable" flow on Android, so iOS mostly needs the transport (legacy `Transport` adapter, or migrate to DMK; native Swift for Nova) | Small–medium |
| **4. Bluetooth-only, old library** | Rainbow, Rabby, Keplr, Lace, Backpack forks | Need a new USB path and UI. They'll be pushed to DMK anyway, since the legacy BLE package is deprecated | Medium |
| **5. Closed** | Phantom, Exodus, Zerion, Solflare, Xverse, Coinbase, Trust | Only if the vendor chooses. Market pull comes from tiers 1–2 shipping first | Their call |

**Caveat for every tier:** users need a Ledger app with CCID on. Today that means sideloading on a Nano S/S Plus, until Ledger ships CCID in signed apps (§4–5).

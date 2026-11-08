# Prior art catalog + search log

What already exists (and what provably didn't turn up), so nobody repeats the same searches. All GitHub paths are on the default branch unless noted. Full URLs in [`SOURCES.md`](SOURCES.md).

---

## 1. Directly reusable prior art

| Project / file | What it is | How it helps us | Read? |
|---|---|---|---|
| `IronicDeGawd/EthOnline2026-Amulet` → `tools/fake-ledger/fake_nano_x.py` (117 lines) | Python (`bless`) fake **Nano X BLE peripheral**: real UUIDs, Ledger BLE framing, MTU handshake, canned ETH replies (GET PUBLIC KEY, SIGN TX). Can't rehearse pairing. | Swap canned `apdu()` for real HID (`ledgerblue`) → Nano S Plus→BLE bridge (IDEAS B1) | Yes, fully |
| `blockchain-dev-tools/open-ledger-app` | "Open Ledger App": **Android phone emulating a Nano X** over BLE (Flutter + Rust). iOS scaffolding only. Host-wallet compatibility matrix explicitly "Unverified". Docs: `docs/reference/ble.md`, `docs/testing/ble-wallets.md`; harness `apps/mobile-flutter/tool/e2e/` (Rust ble-central, Python harness) | Proves Android BLE-peripheral half; protocol doc; test harness ideas | README + BLE docs |
| `LedgerHQ/ledger-live` (`develop`) → `apps/ledger-live-mobile/src/services/registerTransports.ts`, `src/screens/Settings/index.tsx`, `src/screens/Settings/Debug/Connectivity/{index,DebugHttpTransport}.tsx`; `libs/live-dmk-mobile/src/transport/{HttpProxyDmkTransport,DeviceManagementKitHTTPProxyTransport}.ts` | Ledger Live Mobile transport registry, hidden debug menu, HTTP-proxy device | Transport plug-in seam for a CCID module; proxy protocol; debug menu | Yes |
| `machinomy/ledgerjs` → `packages/hw-http-proxy-devserver/src/cmd.js` | Fork of ledgerjs: express + ws + node-hid APDU proxy server (record/replay) | Server side for Ledger Live HTTP proxy | Yes (head) |
| `machinomy/ledgerjs` → `packages/hw-transport-webauthn/src/TransportWebAuthn.js` | Historical U2F/WebAuthn APDU tunnel | Mechanism reference (now dead in current SDK) | Yes |
| `LedgerHQ/ledger-secure-sdk` (`API_LEVEL_LNS`) → `lib_stusb_impl/usbd_impl.c`, `src/os_io_seproxyhal.c` | Legacy SDK USB descriptors incl. CCID; CCID reply path; default APDUs | CCID descriptor bytes; `B0 01` hello | Yes |
| `LedgerHQ/ledger-secure-sdk` (`master`) → `lib_stusb/src/usbd_ledger.c`, `lib_stusb/src/usbd_ledger_ccid.c`, `lib_stusb/src/usbd_ledger_hid_u2f.c`, `lib_u2f/src/u2f_transport.c`, `Makefile.standard_app` | Current USB stack (HID, HID-KBD, U2F, WebUSB, CCID, CDC), VID/PID override, `ENABLE_USB_CCID` | The one-line flag; proof U2F tunnel is gone | Yes (grep-level; `usbd_ledger_ccid.c` not read in full) |
| `LedgerHQ/app-openpgp` → `Makefile`, `ledger_app.toml` | Official OpenPGP card app: `ENABLE_USB_CCID = 1`, `DISABLE_STANDARD_WEBUSB = 1`; devices nanox, nanos+, stax, flex, apex_p | Zero-build CCID smoke test | Yes |
| `LedgerHQ/app-ethereum` (`develop`) → `Makefile`, `makefile_conf/chain/ethereum.mk` | Official ETH app build config; path/curve params | Where to add `ENABLE_USB_CCID = 1`; derivation permissions | Yes |
| `damonto/sigmo` → `apps/ios/Sigmo/Devices/LocalSmartCard.swift` | iOS eSIM tool using `TKSmartCardSlotManager` with USB readers | Swift API pattern to copy (slot discovery, KVO, transmit) | Yes (first 80 lines) |
| `norsehorse-dev/PGPonyCore` → `Sources/PGPonyCore/Card/USBSmartCardTransport.swift` | OpenPGP over USB-C on iPhone 15+/iPad via YubiKit | Notes on entitlement, timeouts (10 s default!), unplug handling, 61xx chaining | Yes (header) |
| `Yubico/yubikit-ios` → `README.md` | Official statement: USB-C smart-card connection on iOS 16+ needs `com.apple.security.smartcard`; smart-card apps only | Entitlement evidence | Yes (section) |
| `refineid/refineid-apple` → `Documentation/card-transports.md` | Production CCID reader support on iPhone (USB-C, Lightning); iOS 26 `createNFCSlot` | Evidence CCID works on iPhone | Yes (grep) |
| `zackpollard/fuji-cull` → `ios/FujiCull/ICCTransport.swift` | iOS/iPadOS raw PTP over ImageCaptureCore | The two hidden PTP authorization gates | Yes (header) |
| `sohtamei/CrCmd.DPCC.ios` → `CrCmd.DPCC/CameraManager.swift` | Sony camera control on iOS via `requestSendPTPCommand` | Second PTP-on-iOS example | grep |
| `hathach/tinyusb` → `examples/dual/host_hid_to_device_cdc/` (+ `host_info_to_device_cdc`, `dynamic_switch`) | Dual-role USB host+device firmware; boards RP2040, MAX3421, STM32F4/F7/H7, CH32V20X, RA6M5, i.MX RT106x, MCB1800 | Base for translator dongles (IDEAS B3) | README + only.txt |
| `frankmorgner/vsmartcard` | Virtual smart card (vicc/vpcd), Android remote reader, Android HCE card emulator, PC/SC relay (NFC), USB CCID emulator (GadgetFS) | Linux CCID-gadget bridge / NFC relay building blocks | README |
| `danylokos/LiveView` (+ blog danylokos.github.io/0x05) | libusb/libuvc on **jailbroken iPhone 7 Plus, iOS 14.2** with Lightning-to-USB3 adapter | Exact entitlements for raw USB on iOS (jailbreak/TrollStore route) | README, entitlements, blog |
| `finger563/esp-usb-ble-hid` | ESP32-S3: BLE controller → USB Switch Pro Controller (opposite direction) | ESP32-S3 BLE+USB reference only | README |
| `LedgerHQ/blue-loader-python` (`ledgerblue`) → `ledgerblue/BleComm.py` | Official Python Ledger comms incl. BLE | Host-side tooling for bridges/tests | Located only |

## 2. Other related code found (located, not inspected)

- **Swift/iOS BLE Ledger clients:** `Blockstream/green_ios` (`hw/Ledger/BleLedgerConnection.swift`), `novasamatech/nova-wallet-ios` (`LedgerDevice.swift`), `kukai-wallet/kukai-core-swift` (`LedgerService.swift`), `harmony-one/safe` (`BluetoothController.swift`), `benjaminchodroff/LedgerBitcoinSignPSBTSwift` (`Sources/LedgerBitcoinBLE/BLETransport.swift`), `juan-cortes/hw-transport-react-native-ble` (`ios/HwTransportReactNativeBle.swift`), `HawalaSupp/bitcoin-key-generator` (Swift Ledger transport + IOHIDManager), `IronicDeGawd/...` Rust BLE in `fistbump-org/wallet`, `rare-market/rare-os`.
- **iOS smart-card users:** `iebb/NekokoLPA2` (`local_packages/ccid/ios/Classes/CcidPlugin.swift`), `nfcim/ccid` (Flutter), `kitknox/rootshell` (YubiKey), `mondaylabsltd/vela-wallet` (`SmartCardCtapCeremony.swift` + entitlements), `MAGICGrants/wallet-core` (`SecurityKeyOperations.swift`), `MAGICGrants/skylight-wallet` & `spice-wallet` (entitlements), `AkinoKaede/hibiki`, `cyrinux/ichor`, `bsv-blockchain/bsv-browser` (`react-native-yubikey/ios/HybridYubiKeyPiv.swift`), `ahfs-hamburg/flutter_rfid`, `Dev1an/eID-Reader`, `boberito/sc_menu` (macOS), `twocanoes/xcreds` (macOS), `BlockchainCommons/GordianSeedTool-iOS` (`NFCTest.swift`).
- **iOS PTP users:** `jongan69/expo-sony-camera`, `jaminxx-aha/ZPill`, `nangman98/liveshoot`, `swiftraccoon/kenwood`, `Sankew/Tether`, `Th0rgal/fuji-bridge`, `jordanlucero/Obscura`, `erik-sutton95/OpenCine` (mostly macOS).
- **Ledger bridges/transports:** `fsjuhl/LedgerBluetoothBridgeExtension` (Nano X ↔ MetaMask via BLE extension, 2021), `btcpayserver/ledgerwebsocket` (websocket bridge to U2F transport, 2019), `cake-tech/ledger-flutter-plus-plugins` (USB & BLE Flutter), `btchip/ledger-android-library` (Android USB/BLE), `ledger-community/rust-ledger`, `near/near-connect-ledger` (`ledger-executor.js` uses bleno — purpose unknown), `solardev-xyz/freedom-browser` (package.json has `hw-transport-node-hid` + `bleno` — purpose unknown).
- **hw-transport-webauthn users (historical):** `wigwamapp/wigwam`, `madfish-solutions/templewallet-extension`, `Emurgo/yoroi-frontend`, `eosnewyork/eos-transit` (patch scripts).
- **Legacy Ledger apps with CCID:** `bcndev/ledger-app-bytecoin`, `oxen-io/oxen-ledger-app`, `exohood/exocoin-ledger-app`, `Team-Hycon/blue-app-hycon`, `niooss-ledger/lgtm-ledger-app-monero`; Rust SDK `yogh333/ledger-device-rust-sdk` mentions the flag.
- **Legacy apps with `U2F_PROXY_MAGIC`:** `LedgerHQ/app-monero`, `LedgerHQ/app-xrp`, `algorand/ledger-app-algorand`, `cardano-foundation/ledger-app-cardano`, `vacuumlabs/ledger-app-cardano-shelley`, `obsidiansystems/ledger-app-tezos`, `-nervos`, `-avalanche`, `wavesplatform/ledger-app-waves`, `hashgraph/ledger-app-hedera`, `icon-project/ledger-app-icx`, `ArkEcosystem/ledger`, `klever-io/trx-ledger`, `parkerhoyes/bolos-app-otp2fa`, CTF `LedgerDonjon/2021` app-otp.
- **Misc:** `libretro/RetroArch` `input/drivers_hid/iohidmanager_hid.c` (IOHIDManager with `TARGET_OS_IPHONE` ifdef — not inspected); `0xOucan/ledgerscreenreader` (ESP32-S3 SPI sniffer mirroring a broken OLED to a new one — possibly Ledger screen repair); `toastmanAu/ckb-esp32-signer` (ESP32 signer replacing Ledger for CKB).

## 3. Negative results (searched, found nothing) — don't repeat blindly

- **No public attempt** at: Ledger + CryptoTokenKit/TKSmartCard; Ledger + PTP or MIDI; ESP32/RP2040/Teensy/MAX3421 Ledger bridge (`0x2c97` with `tuh_hid`, `USBHost_t36`, `usb_host_hid` → 0 hits); Nano X BLE UUID in any C/C++/Arduino/ESP-IDF/NimBLE code (0 hits); BLE GATT-server Ledger emulators other than the two above.
- Repo searches with 0 relevant hits: "ledger ble emulator", "nano x ble emulator", "ledger nano ios usb", "ledger nano s bluetooth", "hardware wallet usb ble bridge", "trezor bluetooth bridge", "ledger transport ble peripheral", "ledger ccid", "ledger nfc bridge", "seedsigner ledger", "ledger otg android bluetooth relay", "usb host to ble bridge esp32-s3 hid raw", "hardware wallet iphone usb", "bluefy ledger", "iokit usb jailbreak ios hid", "ledger proxy raspberry", "usb midi sysex bridge rp2040 host".
- Code: no `com.apple.security.iokit-user-client-class` + `IOHIDLibUserClient` entitlement files found; no `U2F_PROXY_MAGIC` in current SDK or app-ethereum.
- Web: no evidence of DriverKit/USB HID APIs for iPhone in iOS 26/27; no working Nano S/S Plus ↔ iPhone bridge reports (one third-party article says S/S Plus are simply incompatible with iOS).
- libccid (`LudovicRousseau/CCID`) supported-readers list: lookup was inconclusive (fetch paths failed) — whether Ledger devices are listed is **unknown**.

- Greenfield check (2026-11-04): four web searches (Nano S Plus + iPhone USB-C; Ledger + CCID/CryptoTokenKit; hardware wallet + USB-C iPhone + CCID; Nano S Plus adapter/bridge) and GitHub searches found no public Ledger-over-CCID-on-iOS project. GitHub: `TKSmartCard ledger language:swift` 0 hits; `ledger ccid ios`, `ledger iphone usb` and `ledger nano s plus ios` repos 0 hits; `ENABLE_USB_CCID app-ethereum` 0 hits. Ledger's store page lists the Nano S Plus as having no iOS support. Absence of evidence only: Reddit, X, Discord and private work weren't directly searched.
- `LedgerHQ/app-openpgp` on iOS (2026-11-04): its docs have no iOS content, and GitHub code search for iOS/iPhone/TKSmartCard in the repo returned nothing. Code search for `"ENABLE_USB_CCID = 1" filename:Makefile` returned only this app.
- Ledger Security Key app on iPhone (2026-11-04): web searches found no report of a Nano S Plus working or failing as a FIDO key on a USB-C iPhone. The app's README doesn't mention iOS.

## 4. Search log (founding session, 2026-11-04)

**Web searches** (query → key takeaway):
1. "Ledger Nano S iPhone bluetooth bridge ESP32 USB host adapter" → no existing bridge; generic ESP32 bridge projects only.
2. "iOS TKSmartCard USB-C smart card reader third-party app com.apple.security.smartcard iPhone 15 CCID" → iOS 16 CCID support; Twocanoes; reader compatibility varies; forum threads 735215 / 749896.
3. "ImageCaptureCore requestSendPTPCommand iOS …" → iOS 15.2 availability; forum 656878 NotAuthorized error.
4. "DriverKit iPhone iOS 26 OR iOS 27 …" → "Not on iOS" (forum 763677); USB Ethernet suggestion (802640); iPad DriverKit WWDC22.
5. "Ledger Live mobile debug HTTP transport proxy …" → Speculos clients doc, `ledger-live-http-proxy.py`, `DEBUG_COMM_HTTP_PROXY`.
6. "iOS 27 OR iOS 26 new USB accessory API … CoreHID …" → nothing USB; Wi-Fi Aware; AccessoryLiveActivities; iOS 27 shipped Sept 2026.
7. "jailbreak status 2026 TrollStore … Dopamine palera1n …" → conflicting third-party sites; palera1n docs authoritative.
8. "Ledger Nano S end of support … sideload … Nano S Plus" → 2025 EOL for Nano S; sideload only S/S+; custom CA breaks Genuine Check.
9. "iPhone 15 USB-C Raspberry Pi USB gadget ethernet CDC ECM NCM …" → ESP32 forum: NCM flaky, ECM better detection, suspend/resume issues.
10. "Safari iOS WebAuthn USB-C security key U2F CTAP1 iPhone 15 …" → Yubico compat (iPhone 15+ USB-C OK; no WKWebView).
11. "\"com.apple.security.smartcard\" iOS entitlement TKSmartCardSlotManager default nil …" → conflicting guidance (Yubico vs DTS).

**Fetched pages:** palera1n Dopamine/TrollStore page (version ranges); danylokos blog 0x05 (entitlements, adapter, power); esp32.com thread (blocked by bot check — unverified).

**GitHub code searches (gh api search/code):** Nano X UUID (+bleno/peripheral/esp32/NimBLE/GATT/python), `HAVE_USB_CLASS_CCID`, `TKSmartCardSlotManager language:swift`, `requestSendPTPCommand language:swift`, `hw-transport-webauthn`, `DebugHttpTransport`, `httpdebug repo:LedgerHQ/ledger-live`, `U2F_PROXY_MAGIC filename:Makefile`, `apduHex hw-transport-node-hid express`, TinyUSB dual examples, `IOHIDManager 0x2c97`, `TKSmartCard ledger`, `usb_host_hid ledger`, `IOHIDManagerCreate TARGET_OS_IPHONE`, iokit-user-client entitlements, `com.apple.security.smartcard path:ios`, `com.apple.security.smartcard YubiKit`, SDK `usbd_ledger_ccid`, SDK `lib_u2f`, app-ethereum U2F/scramble.

**Practical notes for future research sessions:**
- In a cloud Claude Code session, `gh api repos/<other-owner>/...` was blocked (scoped to attached repos), but **public files were readable via `https://raw.githubusercontent.com/<owner>/<repo>/<branch>/<path>`** and `gh api -X GET search/code` worked across GitHub (rate limit ~10 requests/min → sleep ~7 s between).
- Ledger SDK branches: `master` (current, Nano S Plus/X/Stax/Flex), `API_LEVEL_LNS` (legacy Nano S). `lib_stusb_impl/usbd_impl.c` exists only on the legacy branch.

## 5. Wallet integration research (2026-11-08)

Full search log with every query: [`WALLET_INTEGRATION.md`](WALLET_INTEGRATION.md) §6.

**New prior art:**

| Project / file | What it is | How it helps | Read? |
|---|---|---|---|
| `LedgerHQ/device-sdk-ts` → `packages/transport/rn-hid` | DMK React Native USB transport, Android-only (Kotlin) with a platform-neutral `NativeModuleWrapper` | **Main target:** add an iOS Swift module (CryptoTokenKit) under the same contract | Yes |
| `LedgerHQ/device-sdk-ts` → `apps/mobile` | DMK RN sample app with an iOS project | Test harness for the iOS module | Located |
| `LedgerHQ/ledger-live` → `libs/live-dmk-mobile` | Ledger Live's DMK wiring; adds `RNHidTransportFactory` on iOS too | Ledger Live picks up an iOS rn-hid with no wiring change | Yes |
| `MetaMask/accounts` → `packages/keyring-eth-ledger-bridge/src/dmk/ledger-dmk-bridge.ts` | MetaMask DMK bridge, takes a single `transportFactory` | Needs multi-factory support for USB | grep-level |
| `RabbyHub/rabby-mobile` → `packages/eth-keyring-ledger` | Ledger keyring with an injectable `getTransport` + `transportType` | Smallest third-party seam | grep-level |
| `LedgerHQ/ts-libs` → `libs/hw-transport` | New home of the legacy `Transport` base class | For a legacy-API CCID transport | Tree only |

**Negative results (2026-11-08):**

- No LedgerHQ issue or PR mentions CCID on iOS, iPhone USB for apps, CryptoTokenKit with Ethereum, or CCID time extensions. Searched `ledger-secure-sdk` (ccid, "time extension", smartcard), `app-ethereum` (ccid), `ledger-live` (ccid; "nano s plus" ios), `device-sdk-ts` (ccid; ios), org-wide CryptoTokenKit and iphone usb.
- No Ledger CLA bot in workflows.
- No source says whether an iOS central can discover a peripheral advertised on the same phone. Two web searches turned up nothing.
- No photo or screenshot import in MetaMask Mobile's QR-hardware scanner.
- No `@ledgerhq` dependency in `Uniswap/interface`, `BlueWallet`, `status-im/status-app` per code search (the index may be incomplete).
- No current Ledger native Swift SDK; the iOS BLE SDKs are archived.

**Practical note:** `git grep` on a `--filter=blob:none` clone fetches blobs one by one and is very slow. Use `git sparse-checkout set --no-cone <paths>` and then grep. macOS has no `timeout`.

**Mobile Ledger support survey (2026-11-08), see WALLET_INTEGRATION.md §7.** Code searches for `package.json` dependents:
- `"@ledgerhq/react-native-hid"`: 28 hits, incl. bitpay/bitpay-app, Emurgo/yoroi, perawallet/pera-react-native, helium/wallet-app, CityOfZion/neon-wallet-mobile, tonwhales/wallet, xarmian/voi_wallet, MoonletLabs/wallet-app, SwissBitcoinPay/app, casperholders-mobile, TanglePay-Mobile, makkii.
- `"device-transport-kit-react-native-hid"`: 6 hits: AmbireTech/extension (mobile), LedgerHQ/device-sdk-ts, LedgerHQ/ledger-live.
- `"@ledgerhq/react-native-hw-transport-ble"`: ~60, incl. MetaMask, Rainbow, Rabby, BitPay, Yoroi, Lace, Keplr forks, Backpack forks, Station, Pera, Helium.
- `"device-transport-kit-react-native-ble"`: 17, incl. MetaMask, safe-global/safe-wallet-monorepo, ava-labs/core-mobile, AmbireTech/extension, OneKeyHQ/hardware-js-sdk.

No public Coinbase Wallet help page on mobile Ledger support was found.

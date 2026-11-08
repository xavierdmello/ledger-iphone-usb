# Sources

Every external source used in the founding research session (2026-11-04). Tags: [V] read directly, [S] via search summary.

## Apple / iOS platform

- [V/S] Apple — Use a smart card on iPhone and iPad (deployment guide): https://support.apple.com/guide/deployment/use-a-smart-card-on-iphone-and-ipad-dep8b8c8927a/web
- [S] Apple — `com.apple.security.smartcard` entitlement: https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.security.smartcard
- [S] Apple — `TKSmartCardSlotManager`: https://developer.apple.com/documentation/cryptotokenkit/tksmartcardslotmanager
- [S] Apple forums — TKSmartCardSlotManager iOS (DTS: entitlement macOS-only): https://developer.apple.com/forums/thread/683127
- [S] Apple forums — Using CryptoTokenKit on iOS to read smart card certificates: https://developer.apple.com/forums/thread/735215
- [S] Apple forums — Communicating with smart card readers on USB-C in iOS: https://developer.apple.com/forums/thread/749896
- [S] Apple forums — USBDriverKit and iOS 18 / iPhone 16 (DTS: "Not on iOS"): https://developer.apple.com/forums/thread/763677
- [S] Apple forums — Custom USB network device driver on iPhone (use built-in USB Ethernet driver): https://developer.apple.com/forums/thread/802640
- [S] Apple forums — Can iOS communicate with a non-MFi device over USB-C?: https://developer.apple.com/forums/thread/756763
- [S] Apple forums — Allow app access to USB accessory: https://developer.apple.com/forums/thread/739913
- [S] Apple forums — iOS PTP command NotAuthorized (-21249): https://developer.apple.com/forums/thread/656878
- [S] Apple — `ICCameraDevice.requestSendPTPCommand(_:outData:completion:)`: https://developer.apple.com/documentation/imagecapturecore/iccameradevice
- [S] Apple — External Accessory framework: https://developer.apple.com/documentation/externalaccessory
- [S] WWDC22 — Bring your driver to iPad with DriverKit: https://developer.apple.com/videos/play/wwdc2022/110373/
- [S] Twocanoes — iOS 16 includes smart card reader support: https://twocanoes.com/ios-16-includes-smart-card-reader-support/
- [S] Twocanoes — Smart Card Utility for iOS/iPadOS guide: https://twocanoes.com/knowledge-base/scu-ios-ipados-guide/
- [S] 9to5Mac — iOS 26 Wi-Fi Aware: https://9to5mac.com/2025/06/20/ios-26-to-let-third-party-apps-build-their-own-airdrop-alternative/
- [S] 9to5Mac — iOS 26.5 AccessoryLiveActivities (EU): https://9to5mac.com/2026/03/30/ios-26-5-adds-live-activities-support-for-third-party-accessories-in-the-eu/
- [S] Wikipedia — iOS 26: https://en.wikipedia.org/wiki/IOS_26
- [S] Yubico — Security key compatibility on iOS/iPadOS: https://developers.yubico.com/WebAuthn/Supporting_FIDO2_Security_Keys_on_iOS_or_iPadOS/Security_Key_Compatibility.html
- [S] MacRumors — Safari supports NFC/USB/Lightning FIDO2 keys in iOS 13.3: https://www.macrumors.com/2019/11/12/ios-13-3-fido2-security-key-support-safari/
- [S, page blocked] ESP32 forum — USB NCM/ECM behavior with iOS: https://esp32.com/viewtopic.php?p=145283 (and related p=152866)

## Jailbreak / TrollStore

- [V] palera1n docs — Installing Dopamine (TrollStore): https://docs.palera.in/installing-dopamine-trollstore/
- [S] iClarified jailbreak guide 2026: https://www.iclarified.com/jailbreak
- [S] AppleFirmwares — iOS jailbreak status (Oct 2026): https://www.applefirmwares.com/blog/ios-jailbreak-status
- [V] danylokos — LiveView blog post (libusb on jailbroken iPhone): http://danylokos.github.io/0x05

## Ledger

- [S] The Block — Memory constraints behind Ledger ending Nano S software support: https://www.theblock.co/post/360100/memory-constraints-behind-ledgers-decision-to-end-nano-s-software-support-says-cto
- [S] Blockworks — Ledger Nano S support ending: https://blockworks.co/news/ledger-nano-s-support-ending
- [S] Ledger developer docs — deliver / sideloading: https://developers.ledger.com/docs/device-app/deliver
- [S] Speculos — clients: https://speculos.ledger.com/user/clients.html
- [S] npm — @ledgerhq/hw-transport-node-speculos: https://www.npmjs.com/package/@ledgerhq/hw-transport-node-speculos
- [S] chainsec — "Can the Ledger Nano S connect to an iPhone?" (says no): https://www.chainsec.io/ledger-nano-s-iphone

## GitHub — Ledger code

- [V] ledger-live `registerTransports.ts`: https://github.com/LedgerHQ/ledger-live/blob/develop/apps/ledger-live-mobile/src/services/registerTransports.ts
- [V] ledger-live `DebugHttpTransport.tsx`: https://github.com/LedgerHQ/ledger-live/blob/develop/apps/ledger-live-mobile/src/screens/Settings/Debug/Connectivity/DebugHttpTransport.tsx
- [V] ledger-live Connectivity `index.tsx`: https://github.com/LedgerHQ/ledger-live/blob/develop/apps/ledger-live-mobile/src/screens/Settings/Debug/Connectivity/index.tsx
- [V] ledger-live Settings `index.tsx` (debug-menu taps): https://github.com/LedgerHQ/ledger-live/blob/develop/apps/ledger-live-mobile/src/screens/Settings/index.tsx
- [V] ledger-live `HttpProxyDmkTransport.ts`: https://github.com/LedgerHQ/ledger-live/blob/develop/libs/live-dmk-mobile/src/transport/HttpProxyDmkTransport.ts
- [V] ledger-live `DeviceManagementKitHTTPProxyTransport.ts`: https://github.com/LedgerHQ/ledger-live/blob/develop/libs/live-dmk-mobile/src/transport/DeviceManagementKitHTTPProxyTransport.ts
- [V] SDK legacy `usbd_impl.c` (CCID descriptor): https://github.com/LedgerHQ/ledger-secure-sdk/blob/API_LEVEL_LNS/lib_stusb_impl/usbd_impl.c
- [V] SDK legacy `os_io_seproxyhal.c` (CCID reply, default APDUs): https://github.com/LedgerHQ/ledger-secure-sdk/blob/API_LEVEL_LNS/src/os_io_seproxyhal.c
- [V] SDK current `usbd_ledger.c`: https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/lib_stusb/src/usbd_ledger.c
- [V] SDK current `usbd_ledger_hid_u2f.c`: https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/lib_stusb/src/usbd_ledger_hid_u2f.c
- [—] SDK current `usbd_ledger_ccid.c` (located, not read): https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/lib_stusb/src/usbd_ledger_ccid.c
- [V] SDK current `lib_u2f/src/u2f_transport.c`: https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/lib_u2f/src/u2f_transport.c
- [V] SDK current `Makefile.standard_app`: https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/Makefile.standard_app
- [V] app-openpgp `Makefile` / `ledger_app.toml`: https://github.com/LedgerHQ/app-openpgp
- [V] app-ethereum `Makefile`: https://github.com/LedgerHQ/app-ethereum/blob/develop/Makefile
- [V] app-ethereum `makefile_conf/chain/ethereum.mk`: https://github.com/LedgerHQ/app-ethereum/blob/develop/makefile_conf/chain/ethereum.mk
- [—] ledgerblue `BleComm.py`: https://github.com/LedgerHQ/blue-loader-python
- [V] hw-transport-webauthn (fork): https://github.com/machinomy/ledgerjs/tree/HEAD/packages/hw-transport-webauthn
- [V] hw-http-proxy-devserver (fork): https://github.com/machinomy/ledgerjs/tree/HEAD/packages/hw-http-proxy-devserver
- [V] bytecoin legacy app Makefile (CCID flags): https://github.com/bcndev/ledger-app-bytecoin/blob/HEAD/Makefile

## GitHub — prior art & references

- [V] fake_nano_x.py: https://github.com/IronicDeGawd/EthOnline2026-Amulet/blob/HEAD/tools/fake-ledger/fake_nano_x.py
- [V] open-ledger-app: https://github.com/blockchain-dev-tools/open-ledger-app
- [V] sigmo `LocalSmartCard.swift`: https://github.com/damonto/sigmo/blob/HEAD/apps/ios/Sigmo/Devices/LocalSmartCard.swift
- [V] PGPonyCore `USBSmartCardTransport.swift`: https://github.com/norsehorse-dev/PGPonyCore/blob/HEAD/Sources/PGPonyCore/Card/USBSmartCardTransport.swift
- [V] Yubico yubikit-ios README: https://github.com/Yubico/yubikit-ios
- [V] refineid card transports: https://github.com/refineid/refineid-apple/blob/HEAD/Documentation/card-transports.md
- [V] Expo apple-targets smart-card skill: https://github.com/EvanBacon/expo-apple-targets/blob/HEAD/skills/apple-targets/smart-card.md
- [V] fuji-cull `ICCTransport.swift`: https://github.com/zackpollard/fuji-cull/blob/HEAD/ios/FujiCull/ICCTransport.swift
- [V] CrCmd.DPCC.ios `CameraManager.swift`: https://github.com/sohtamei/CrCmd.DPCC.ios/blob/HEAD/CrCmd.DPCC/CameraManager.swift
- [V] TinyUSB dual example: https://github.com/hathach/tinyusb/tree/master/examples/dual/host_hid_to_device_cdc
- [V] vsmartcard: https://github.com/frankmorgner/vsmartcard
- [V] LiveView: https://github.com/danylokos/LiveView
- [V] esp-usb-ble-hid: https://github.com/finger563/esp-usb-ble-hid
- [S] kolabs-dev/isim PR 761 (CryptoTokenKit on virtual readers): https://github.com/kolabs-dev/isim/pull/761
- [—] fsjuhl/LedgerBluetoothBridgeExtension: https://github.com/fsjuhl/LedgerBluetoothBridgeExtension
- [—] btcpayserver/ledgerwebsocket: https://github.com/btcpayserver/ledgerwebsocket
- [—] cake-tech/ledger-flutter-plus-plugins: https://github.com/cake-tech/ledger-flutter-plus-plugins
- [—] btchip/ledger-android-library: https://github.com/btchip/ledger-android-library

## Added 2026-11-04 (Security Key and CCID review)

- [V] Ledger Security Key app: https://github.com/LedgerHQ/app-security-key
- [S] Ledger developer docs, Security Key: https://developers.ledger.com/docs/ai-tools/hardware-security/security-key.md
- [V] SDK current `lib_ccid/src/ccid_cmd.c`: https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/lib_ccid/src/ccid_cmd.c
- [V] SDK current `lib_stusb/src/usbd_ledger_ccid.c`: https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/lib_stusb/src/usbd_ledger_ccid.c
- [V] Ethereum app APDU spec: https://github.com/LedgerHQ/app-ethereum/blob/develop/doc/apdu.md
- [V] OpenPGP app README (T=0 large-response note): https://github.com/LedgerHQ/app-openpgp
- [V] OpenPGP app source, reviewed at `f3614ff`: https://github.com/LedgerHQ/app-openpgp
- [V] PCSC issue on the Ledger empty-ATR bug: https://github.com/LudovicRousseau/PCSC/issues/237
- [V] SDK `Makefile.standard_app`: https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/Makefile.standard_app
- [V] Ethereum app repo: https://github.com/LedgerHQ/app-ethereum
- [S] Ledger VS Code extension docs (sideloading): https://developers.ledger.com/docs/device-app/beginner/vscode-extension
- [S] Ledger embedded tools docs (unsigned apps, developer certificate): https://developers.ledger.com/docs/device-app/develop/tools
- [S] Community Nano S Plus sideload guide: https://github.com/MudwoodLabs/radiant-ledger-guide

## Added 2026-11-08 (wallet integration research, see WALLET_INTEGRATION.md)

- [V] DMK repo (`device-sdk-ts`, read at `44ea470`): https://github.com/LedgerHQ/device-sdk-ts
- [V] DMK Transport interface: https://github.com/LedgerHQ/device-sdk-ts/blob/develop/packages/device-management-kit/src/api/transport/model/Transport.ts
- [V] DMK rn-hid NativeModuleWrapper: https://github.com/LedgerHQ/device-sdk-ts/blob/develop/packages/transport/rn-hid/src/api/transport/NativeModuleWrapper.ts
- [V] DMK rn-hid factory (Android-only gate): https://github.com/LedgerHQ/device-sdk-ts/blob/develop/packages/transport/rn-hid/src/api/RNHidTransportFactory.ts
- [V] DMK CONTRIBUTING: https://github.com/LedgerHQ/device-sdk-ts/blob/develop/CONTRIBUTING.md
- [V] Ledger Live CONTRIBUTING: https://github.com/LedgerHQ/ledger-live/blob/develop/CONTRIBUTING.md
- [V] Ledger Live Mobile registerTransports: https://github.com/LedgerHQ/ledger-live/blob/develop/apps/ledger-live-mobile/src/services/registerTransports.ts
- [V] live-dmk-mobile useDeviceManagementKit: https://github.com/LedgerHQ/ledger-live/blob/develop/libs/live-dmk-mobile/src/hooks/useDeviceManagementKit.tsx
- [V] Ledger Live onboarding iOS gating: https://github.com/LedgerHQ/ledger-live/blob/develop/apps/ledger-live-mobile/src/screens/Onboarding/steps/deviceSelection.tsx
- [V] SDK `ccid_types.h` (unused time-extension constant): https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/lib_ccid/include/ccid_types.h
- [V] SDK PR template (API_LEVEL cherry-pick): https://github.com/LedgerHQ/ledger-secure-sdk/blob/master/.github/pull_request_template.md
- [V] app-ethereum PR template: https://github.com/LedgerHQ/app-ethereum/blob/master/.github/pull_request_template.md
- [V] `LedgerHQ/ts-libs` (new home of `hw-transport`): https://github.com/LedgerHQ/ts-libs
- [V] npm deprecation notices: https://www.npmjs.com/package/@ledgerhq/react-native-hw-transport-ble , https://www.npmjs.com/package/@ledgerhq/react-native-hid
- [V] Archived Ledger native SDKs: https://github.com/LedgerHQ/hw-transport-ios-ble , https://github.com/LedgerHQ/hw-transport-android-ble
- [V] Ledger Button / Wallet Provider README: https://github.com/LedgerHQ/ledger-button-public
- [V] app-security-key #21 (Nano S Plus + iPhone OTG FIDO): https://github.com/LedgerHQ/app-security-key/issues/21
- [V] SDK CCID PRs #1162, #499: https://github.com/LedgerHQ/ledger-secure-sdk/pull/1162 , https://github.com/LedgerHQ/ledger-secure-sdk/pull/499
- [V] MetaMask Mobile (read at `bb6ce31`; LICENSE, `app/core/Engine/wallet-init/keyrings.ts`, `app/core/Ledger/*`, `UI/QRHardware`): https://github.com/MetaMask/metamask-mobile
- [V] MetaMask LedgerDmkBridge: https://github.com/MetaMask/accounts/blob/main/packages/keyring-eth-ledger-bridge/src/dmk/ledger-dmk-bridge.ts
- [V] Rainbow (read at `2101aaf`; `src/features/hardware-wallet`): https://github.com/rainbow-me/rainbow
- [V] Rabby Mobile (`c8bd2f5`; `packages/eth-keyring-ledger/src/LedgerKeyring.ts`, `apps/mobile/src/core/utils/getKeyringParams.ts`): https://github.com/RabbyHub/rabby-mobile
- [S] Yubico — CryptoTokenKit extension on iOS: https://www.yubico.com/blog/how-to-implement-a-cryptotokenkit-extension-on-ios/
- [S] Apple forums — CryptoTokenKit extension accessing External Accessory: https://developer.apple.com/forums/thread/654074
- [S] Apple — Core Bluetooth overview (roles): https://developer.apple.com/library/archive/documentation/NetworkingInternetWeb/Conceptual/CoreBluetooth_concepts/CoreBluetoothOverview/CoreBluetoothOverview.html
- [S] Keystone × MetaMask Mobile (camera↔screen flow): https://support.keyst.one/3rd-party-wallets/eth-and-web3-wallets-keystone/metamask-mobile
- [S] SubWallet Keystone guide (photo upload, contrast): https://docs.subwallet.app/main/mobile-app-user-guide/cold-wallet-management/connect-keystone-devices
- [S] Ledger Nano S Plus shop page (no iOS): https://shop.ledger.com/products/ledger-nano-s

## Added 2026-11-08 (mobile Ledger support survey, WALLET_INTEGRATION.md §7)

- [V] Ambire mobile transport service: https://github.com/AmbireTech/extension/blob/main/src/mobile/services/ledger/ledgerTransportService.ts
- [V] Safe{Wallet} mobile DMK service: https://github.com/safe-global/safe-wallet-monorepo/blob/dev/apps/mobile/src/services/ledger/ledger-dmk.service.ts
- [V] Core mobile LedgerService: https://github.com/ava-labs/core-mobile/blob/main/packages/core-mobile/app/services/ledger/LedgerService.ts
- [V] BitPay app (Ledger import/pair screens): https://github.com/bitpay/bitpay-app
- [S] Phantom help, Ledger on mobile: https://help.phantom.com/hc/en-us/articles/16519871097875
- [S] Phantom blog, Ledger mobile support: https://phantom.com/learn/blog/phantom-ledger-mobile-support
- [S] Exodus × Ledger: https://www.exodus.com/ledger
- [S] Zerion help, Ledger: https://help.zerion.io/en/articles/9630805-connect-your-ledger-device-to-zerion
- [S] Solflare docs, connect Ledger: https://docs.solflare.com/solflare/onboarding/mobile/connect-a-ledger-wallet
- [S] Xverse help, Ledger on mobile: https://support.xverse.app/hc/en-us/articles/46388768007693-How-to-Connect-Your-Ledger-to-Xverse-on-Mobile
- [S] Keplr mobile Ledger guide: https://keplr.crunch.help/en/new-keplr-mobile-guides/connecting-ledger-mobile
- [S] Rabby, connecting your Ledger: https://support.rabby.io/en/articles/14195191-connecting-your-ledger
- [S] Trust Wallet Ledger FAQ: https://community.trustwallet.com/t/using-trust-wallet-with-your-ledger-hardware-wallet-frequently-asked-questions-faq/680818
- [S] Ledger blog, MetaMask Mobile: https://ledger.com/blog-you-can-now-use-your-ledger-with-metamask-mobile
- [S] Criptonoticias, MetaMask Bluetooth (Android note): https://criptonoticias.com/seguridad-bitcoin/ledger-protege-wallets-moviles-metamask-bluetooth
- [S] Nova Wallet, Nano S/S Plus Android-only: https://docs.novawallet.io/nova-wallet-wiki/wallet-management/hardware-wallets/ledger-devices/add-ledger-nano-s-or-nano-s-plus-account-to-nova-wallet-android-only
- [S] Pera roadmap, USB for Nano S: https://roadmap.perawallet.app/feature-requests/p/enable-usb-connectivity-for-ledger-nano-s
- [S] Ledger support, Nano X Bluetooth/OTG (iOS USB unsupported): https://support.ledger.com/article/360019138694-zd

## Added 2026-11-08 (Robinhood Chain)

- [V] Official RPC, `eth_chainId` → `0x1237` via curl: https://rpc.mainnet.chain.robinhood.com
- [V] Blockscout explorer: https://robinhoodchain.blockscout.com
- [S] Robinhood docs, connecting to Robinhood Chain: https://docs.robinhood.com/chain/connecting
- [S] Revoke.cash, add Robinhood Chain to MetaMask: https://revoke.cash/learn/wallets/add-network/robinhood-chain
- CocoaPods issue #12798, "path name contains null byte": https://github.com/CocoaPods/CocoaPods/issues/12798
- CocoaPods issue #12866, pnpm monorepo null byte: https://github.com/CocoaPods/CocoaPods/issues/12866
- DMK monorepo: https://github.com/LedgerHQ/device-sdk-ts

# Forks: where the code lives

This repo holds the research, the docs and the patch files. The code changes live in forks of Ledger's repos, each on a branch named `ios-ccid-transport`. Nothing has been proposed to Ledger yet. Opening any PR or issue upstream needs the user's go-ahead (D22).

| Piece | Fork and branch | Upstream base | What it changes | Tested |
|---|---|---|---|---|
| **DMK iOS USB module** | [xavierdmello/device-sdk-ts @ ios-ccid-transport](https://github.com/xavierdmello/device-sdk-ts/tree/ios-ccid-transport) | `LedgerHQ/device-sdk-ts` `44ea4703` | `packages/transport/rn-hid`: Swift `LDMKTransportHIDModule` (CCID through CryptoTokenKit), podspec, iOS platform gate, README, changeset (D31) | Builds for iOS. Used by the Ledger Live fork on the iPhone (E9) |
| **Ledger Wallet (Ledger Live mobile)** | [xavierdmello/ledger-live @ ios-ccid-transport](https://github.com/xavierdmello/ledger-live/tree/ios-ccid-transport) | `LedgerHQ/ledger-live` `8baa24be` | pnpm patch bringing in the DMK module; Nano S Plus allowed on iOS; USB discovery and "Continue with USB" on iOS; handling of sessions with no dashboard; UIScene and Xcode 27 build fixes (D32, D33) | Installed on the iPhone 16 Plus; connects to the Nano S Plus over USB-C (E9). Account, Receive and Send still to confirm |
| **Ethereum app with CCID** | [xavierdmello/app-ethereum @ ios-ccid-transport](https://github.com/xavierdmello/app-ethereum/tree/ios-ccid-transport) | `LedgerHQ/app-ethereum` `master` `f7985b4` (identical to tag 1.23.0) | `Makefile`: `ENABLE_USB_CCID = 1`, `DISABLE_STANDARD_WEBUSB = 1`, `DISABLE_OS_IO_STACK_USE = 1`. Same as [`ledger/app-ethereum-1.23.0-ccid.patch`](../ledger/app-ethereum-1.23.0-ccid.patch) | On hardware (E3–E8). Same code as the tested 1.23.0 build |
| **SDK CCID time extensions** | [xavierdmello/ledger-secure-sdk @ ios-ccid-transport](https://github.com/xavierdmello/ledger-secure-sdk/tree/ios-ccid-transport) | `LedgerHQ/ledger-secure-sdk` `master` `4247a63` | Sends CCID time extensions while an APDU waits on the app, so reviews longer than ~5 s work. Same as [`ledger/ledger-secure-sdk-v27.1.5-ccid-time-extension.patch`](../ledger/ledger-secure-sdk-v27.1.5-ccid-time-extension.patch) | The v27.1.5 version is on hardware (E7, E7b, E8). Applied to `master` cleanly; the Ethereum app compiles against it (Nano S Plus). Not yet on hardware |

## Which to use

- **To reproduce the tested device build:** use the patch files in [`ledger/`](../ledger/) with the exact versions in [`RUNBOOK.md`](RUNBOOK.md) §1–2 (Ethereum 1.23.0, SDK v27.1.5).
- **To review or upstream:** use the fork branches; they sit on Ledger's current `master`.
- **To build the iPhone apps:** RUNBOOK §5a (DMK sample) and §5b (Ledger Wallet).

## Known issues

- The `app-ethereum` commit message (`d7f731b`) says personal_sign was tested on hardware. Only address retrieval and transaction signing are recorded (EXPERIMENTS E3–E8). The user chose to leave it as is (2026-11-08); correct the wording if this branch is ever rebased for a PR.

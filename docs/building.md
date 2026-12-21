# Build from source

The two builds are independent. Both start from LedgerHQ commits in [versions.json](../versions.json), verify the patch hashes and work in a new directory under `build/`. They leave existing checkouts alone. Run the commands from the repository root with Git, Python 3.9+ and Bash installed.

## Nano S Plus

Start Docker and run

```sh
./scripts/build-ledger.sh
```

The script fetches Ethereum 1.24.0, its Ethereum plugin SDK submodule and Ledger Secure SDK v27.5.3. It checks the release tags against their pinned commits, applies the patches, then compiles for `nanos2` using the pinned Ledger builder image. The home icon is generated before compilation so its position in the binary matches the release.

Outputs are `build/dist/ethereum.apdu` and `build/dist/ethereum.elf`. This command does not install anything on your device. The [installer](../scripts/install.py) downloads both release files, verifies their hashes and checks the installation commands. Run `python3 scripts/install.py --check` to check the loader without a device or `--download-only` to save the files. After building, run `python3 -m unittest discover -s tests` to check the local installation commands.

### Manual installation

If you have Ledger’s `ledgerblue` 0.1.58 loader installed, download `ethereum.apdu`, `ethereum.elf` and `SHA256SUMS.txt` from v1.1.2. Check both hashes. Quit Ledger Wallet and unlock the Nano S Plus on the dashboard. From the download folder run

```sh
python -m ledgerblue.runScript --targetId 0x33100004 --scp --fileName ethereum.apdu --elfFile ethereum.elf
```

Look for Ethereum USB. Cancel if asked to remove an app. If you previously installed v1.0.2, installing Ethereum USB does not restore Ledger’s official Ethereum app. Use Ledger Wallet on desktop to restore it separately.

## iPhone

Use macOS with Xcode and the iOS SDK, Node.js with npm, Ruby with Bundler and CocoaPods. The project requests Node 26.15.1 in its `.nvmrc`. The build script selects pnpm 12.23.0. The checked-in lockfile uses CocoaPods 1.17.0.

```sh
./scripts/build-ios.sh
```

The script fetches Ledger Live, installs locked dependencies, builds the mobile workspace, runs CocoaPods and packages an unsigned `build/dist/LedgerWalletUSB.ipa`. SideStore signs the app during installation. Each run leaves a separate workspace in `build/ios.*`, including Xcode’s build cache, which can take several GB.

**Where the USB code comes from.** The [device SDK patch](../patches/device-sdk-ts.patch) shows the original Swift, Objective-C and TypeScript changes. Ledger Live consumes the published React Native HID package at version 1.1.0. Its [wallet patch](../patches/ledger-live.patch) includes a pnpm patch for that package, including the compiled JavaScript. Applying the SDK patch a second time inside the wallet would duplicate the changes.

To inspect all four patched source trees without building, run `python3 scripts/sources.py prepare`. Use `--out PATH` to choose a fresh destination.

## Maintaining the patches

Work on the `ios-ccid-transport` branch in the relevant fork, commit the changes and run the following from this repository.

```sh
python3 scripts/sources.py sync
git diff --stat
```

By default, sync reads these local checkouts in `~/forks/`. Pass `--forks PATH` to use another parent directory.

| Fork | What to change |
| --- | --- |
| [ledger-live](https://github.com/xavierdmello/ledger-live/tree/ios-ccid-transport) | Wallet UI, connection flow, packaged transport and dependency locks |
| [device-sdk-ts](https://github.com/xavierdmello/device-sdk-ts/tree/ios-ccid-transport) | Native iOS transport and TypeScript API |
| [app-ethereum](https://github.com/xavierdmello/app-ethereum/tree/ios-ccid-transport) | Device app USB configuration |
| [ledger-secure-sdk](https://github.com/xavierdmello/ledger-secure-sdk/tree/ios-ccid-transport) | Device response timing |

Sync exports the difference between `forkBase` and the fork’s current commit. It tests each patch against `upstream` before saving it and records `forkCommit` and the patch SHA-256. The two device forks track newer development commits than the stable tags used for the release. When rebasing, review both bases in the manifest. After transport changes, update the wallet’s pnpm patch and lockfiles too. A full sync checks that the native iOS files match in both places.

Run `python3 scripts/sources.py check` to test the recorded patches against local Git objects without updating them. A new shallow checkout may need the pinned commits fetched first.

## Releases

The [Ethereum USB changes](../patches/ethereum-usb/) apply after the four fork patches. The installer pins both device files. The SideStore package uses version 3.98.2 (383) for this build of Ledger Wallet 3.98.0. The release IPA hash is in `versions.json`. Locally rebuilt IPA archives can differ.

```sh
cp scripts/install.py build/dist/
python3 scripts/verify-release.py build/dist v1.1.2 > build/dist/SHA256SUMS.txt
```

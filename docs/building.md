# Build from source

The two builds are independent. Both start from LedgerHQ commits in [versions.json](../versions.json), verify the patch hashes and work in a new directory under `build/`. They leave existing checkouts alone. Run the commands from the repository root with Git, Python 3.9+ and Bash installed.

## Nano S Plus

Start Docker and run

```sh
./scripts/build-ledger.sh
```

The script fetches Ethereum 1.24.0, its Ethereum plugin SDK submodule and Ledger Secure SDK v27.5.3. It checks the release tags against their pinned commits, applies the patches, then compiles for `nanos2` using the pinned Ledger builder image. The home icon is generated before compilation so its position in the binary matches the release.

Outputs are `build/dist/ethereum.apdu` and `build/dist/ethereum.elf`. This command does not install anything on your device. The [installer](../scripts/install.py) downloads the published files and checks both hashes before loading them. To download and verify without connecting a device, run `python3 scripts/install.py --download-only`.

To test the installer without accessing USB, run `py scripts/install.py --check` on Windows or `python3 scripts/install.py --check` on macOS and Linux. This verifies the files and starts Ledger’s loader with `--help` in a temporary virtual environment. On Debian or Ubuntu, install `python3-venv` if needed. Linux also requires [Ledger USB permissions](https://github.com/LedgerHQ/udev-rules) for hardware access.

### Manual installation

The Python installer handles both device files. If you already have Ledger’s `ledgerblue` 0.1.58 loader set up, you can instead download `ethereum.apdu`, `ethereum.elf` and `SHA256SUMS.txt` from the same release. Verify both device files against the SHA-256 list first. Quit Ledger Wallet and unlock the Nano S Plus on its dashboard. From that folder in your loader environment, run

```sh
python -m ledgerblue.runScript --targetId 0x33100004 --scp --fileName ethereum.apdu --elfFile ethereum.elf
```

Review the prompts on the device. This replaces the official Ethereum app with the unofficial build.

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

The GitHub release version, iPhone app version and Ethereum version are independent. v1.0.2 adds the Python installer and shortens the device filenames. The wallet and device binaries are unchanged. v1.0.1 corrects the source snapshot for the existing Ledger Wallet USB 3.98.0 and Ethereum 1.24.0 downloads. The earlier v1.0 source tag still contains the retired standalone iPhone app.

For a new release, review the artifacts, update the installer URL and device hashes, SideStore URLs and metadata, README download link and `ipaSha256` in the manifest. Verify the exact files to distribute with

```sh
cp scripts/install.py build/dist/
python3 scripts/verify-release.py build/dist > build/dist/SHA256SUMS.txt
```

The IPA hash identifies the distributed archive. Local Xcode builds and ZIP timestamps can differ. Tag the reviewed commit and attach the four files plus the checksum list to that tag. Check the published URLs against the checksums before pointing SideStore users at the release.

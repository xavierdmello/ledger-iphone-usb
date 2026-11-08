# Runbook: rebuild everything from a clean checkout

How to rebuild and load the patched Ledger app and install LedgerProbe, plus the setup for roadmap step 1. These are the commands that worked on the user's Mac from 2026-11-04 to 2026-11-08. `build/` is gitignored, so on a fresh clone you start from step 1.

## Environment (also in EXPERIMENTS → Environment)

| Thing | Value |
|---|---|
| Mac | Apple M3 Pro, macOS 27, Xcode 27.2. Docker Desktop is installed; its CLI lives in `/Applications/Docker.app/Contents/Resources/bin`, which isn't on `PATH` by default |
| iPhone | iPhone 16 Plus (USB-C), iOS 27.0.1, UDID `00008140-00117D411A61801C`, paired with Xcode, reachable over Wi-Fi (`devicectl` transport `localNetwork`) |
| Apple account | Free Personal Team `Z93LAQCBJR`. Installs expire after 7 days (the current one around 2026-11-11), so rebuild and reinstall when the app stops opening |
| Bundle ID | `com.xavierdmello.ledgerprobe` |
| Ledger | Nano S Plus, firmware 1.7.0, target ID `0x33100004`, a dedicated dev device (D16a). **No custom CA, ever** |
| Simulator | `D17F08FE-8060-483E-B01B-CEB878F801AD` (iOS 27.2). It has no CCID, so `LedgerDevice` returns a stand-in address there |

The iPhone's only port holds the Ledger during tests, so do installs and screenshots over Wi-Fi.

## 1. Patched Ethereum app (CCID plus time extensions)

```bash
export PATH="/Applications/Docker.app/Contents/Resources/bin:$PATH"
open -a Docker   # wait until `docker info` succeeds
cd ~/ledger-ios-usb && mkdir -p build && cd build
IMG=ghcr.io/ledgerhq/ledger-app-builder/ledger-app-dev-tools:latest

# Ethereum app source at tag 1.23.0 (e7cae3d), plus our Makefile flags
git clone --depth 1 --branch 1.23.0 --recurse-submodules https://github.com/LedgerHQ/app-ethereum.git
git -C app-ethereum apply ../ledger/app-ethereum-1.23.0-ccid.patch

# A copy of the image's Nano S Plus SDK (v27.1.5), plus the time-extension fix
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/out" "$IMG" bash -lc 'cp -r $NANOSP_SDK /out/sdk-nanosp'
patch -p0 -d sdk-nanosp < ../ledger/ledger-secure-sdk-v27.1.5-ccid-time-extension.patch   # a plain diff -ruN; the copy isn't a git checkout

docker run --rm --user "$(id -u):$(id -g)" -v "$PWD/sdk-nanosp:/sdk" -v "$PWD/app-ethereum:/app" -w /app -e HOME=/tmp "$IMG" \
  bash -lc 'git config --global --add safe.directory "*"; BOLOS_SDK=/sdk make clean; BOLOS_SDK=/sdk TARGET=nanos2 make -j8'
cat app-ethereum/bin/app.sha256   # 2026-11-08 build: fc68aec93e84c60369e9eb0d20ba5bce9a28a1a5520f1a7e21f00e9e9e84ccee
```

The image tag is `latest`, so a newer image can give a different hash. Check that the SDK is still v27.1.5 (`git -C $NANOSP_SDK describe --tags` inside the image) before you apply the patch.

## 2. Load it onto the Ledger

One-time loader setup. `pyobjc-core` won't build, so install ledgerblue without its dependencies:

```bash
cd ~/ledger-ios-usb/build && /usr/bin/python3 -m venv ledger-venv
ledger-venv/bin/pip install --no-deps ledgerblue
ledger-venv/bin/pip install hidapi protobuf pycryptodomex ecdsa pillow python-gnupg websocket_client nfcpy intelhex python-u2flib-host
```

Load it with the Ledger plugged into the **Mac** and unlocked on the dashboard. Quit Ledger Wallet first so it doesn't hold the device:

```bash
cd ~/ledger-ios-usb/build/app-ethereum && ../ledger-venv/bin/python -m ledgerblue.runScript --targetId 0x33100004 --scp --fileName bin/app.apdu --elfFile bin/app.elf
```

- The Ledger asks you to allow the unsafe manager, then for the PIN, which the user types on the device. "Broken certificate chain" in the output is expected for a user-loaded app.
- The build replaces the official Ethereum app. You can reinstall the official one from Ledger Wallet at any time.
- Over CCID, the app works on macOS too (E7), so `snippets/ccid-probe/mac_probe.swift` is a quick check without the iPhone. Build it with `swiftc`, then ad-hoc codesign it with the entitlements file next to it (E1a).

## 3. LedgerProbe on the iPhone (Wi-Fi)

```bash
U=00008140-00117D411A61801C; DD=~/ledger-ios-usb/build/DerivedData
cd ~/ledger-ios-usb/app/LedgerProbe
xcodebuild -project LedgerProbe.xcodeproj -scheme LedgerProbe -configuration Debug \
  -destination "platform=iOS,id=$U" -derivedDataPath "$DD" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM=Z93LAQCBJR CODE_SIGN_STYLE=Automatic build
xcrun devicectl device install app --device $U "$DD/Build/Products/Debug-iphoneos/LedgerProbe.app"
xcrun devicectl device process launch --device $U com.xavierdmello.ledgerprobe
xcrun devicectl device capture screenshot --device $U --destination ~/Desktop/shot.png
```

- **First signed build on a new machine:** `-allowProvisioningDeviceRegistration` puts the phone in the free profile. Without it the install fails.
- **CoreDevice 4016 or IXRemoteErrorDomain 6** is usually transient (the phone was asleep or briefly unreachable). Unlock the phone and retry.
- **"Developer Mode" / "untrusted developer":** on the iPhone, go to Settings → General → VPN & Device Management and trust the team.
- **Swift packages:** the first build resolves `reown-swift` 2.4.0 (WalletConnect), which needs network access.
- **Debug log:** `DebugLog.swift` writes `Documents/debug.log` in the app container. In the Simulator, read it with `xcrun simctl get_app_container <sim> com.xavierdmello.ledgerprobe data`. On the device, use `xcrun devicectl device copy from --domain-type appDataContainer --domain-identifier com.xavierdmello.ledgerprobe --source Documents/debug.log ...`.
- **Inspecting pages:** web views are inspectable from Safari → Develop on the Mac (iOS 16.4+).

**Simulator build:** use `-destination 'id=D17F08FE-8060-483E-B01B-CEB878F801AD'`, then `xcrun simctl install` / `simctl launch`. This is good for UI and dApp-compatibility work (MetaMask Portfolio was debugged this way), but not for anything over USB.

## 4. Hardware test checklist (for any new host app or module)

Run these states in order and log each one in EXPERIMENTS with exact status words:

1. **Ledger unplugged:** no slot, so the app should wait or prompt, not error out.
2. **Plugged in and locked:** a slot appears; the app gets no card, or `0x5515`.
3. **Unlocked on the dashboard:** the dashboard has no CCID, so there's no card (E1d). Prompt the user to open Ethereum.
4. **Ethereum open:** get the address for `m/44'/60'/0'/0/0` (`E0 02 00 00 …`). It must equal `0xc45c38f6185080E1DCcf3B75bcd015dB93CF0E3D`.
5. **Confirm on the device after waiting more than 10 s:** this checks time extensions; without the SDK patch it fails at about 5.1 s with `CryptoTokenKit Code=-2`.
6. **Reject on the device:** `0x6985`.
7. **Switch apps on the Ledger mid-session, or unplug and replug:** the reader re-enumerates, and the host must reconnect (E1c).

APDU formats are in [`PROTOCOLS.md`](PROTOCOLS.md). Never send or log a seed, PIN or passphrase.

## 5. Roadmap step 1 setup (DMK iOS module, then the Ledger Live fork)

Read [`WALLET_INTEGRATION.md`](WALLET_INTEGRATION.md) §2.2–2.3 first: they cover the native-module contract, file paths and the Swift plan. Then:

- **Where the code goes:** clone the upstream repos **outside this repo**, under `~/forks/`. This repo only holds docs, patches and links.
  - `LedgerHQ/device-sdk-ts`: the DMK monorepo. It holds `packages/transport/react-native/hid` and the `apps/mobile` sample.
  - Later, `LedgerHQ/ledger-live`, for `apps/ledger-live-mobile` and the `NOT_SUPPORTED_DEVICES_IOS` gate.
  - Fork each one to the user's GitHub (`xavierdmello/…`) and push branches named `ios-ccid-transport` there. Done 2026-11-08 for all four repos, including app-ethereum and ledger-secure-sdk; see [`FORKS.md`](FORKS.md). **Don't open a PR or issue upstream without the user's go-ahead** (D22).
- **Commits:** commit as the user, with no AI attribution (CLAUDE.md).
- **Toolchain:** the DMK repo uses pnpm with a pinned Node version (check `.nvmrc` / `package.json` `packageManager`) plus CocoaPods for the RN iOS app. Use `pnpm i`, then the `apps/mobile` iOS build. Build for the device with the same team and Wi-Fi install as step 3. The sample's bundle ID must be changed to something under the free team, such as `com.xavierdmello.dmkmobile`.
- **Smallest first milestone:**
  1. Make `isSupported` true on iOS.
  2. `startScan` lists the `Ledger … CCID` slot as a discovered device.
  3. `connectDevice` opens a session.
  4. `sendApdu` returns the address from checklist item 4 in the sample app.

  Then run the rest of the checklist.
- **Reference implementation:** `app/LedgerProbe/LedgerProbe/LedgerDevice.swift` already does slot discovery, session handling, APDU chunking and the "not ready" status mapping. Port that logic; don't reinvent it.
- **Definition of done for the module:**
  - Checklist 1–7 pass in `apps/mobile` on the iPhone.
  - The diff is small and reviewable.
  - The Kotlin module's behaviour is mirrored where it makes sense.
  - The results are logged in EXPERIMENTS, and the branch is pushed to the user's fork.
- **Definition of done for the Ledger Live fork:** Ledger Wallet on the iPhone lists the Nano S Plus over USB-C, shows the ETH account address on the device, and signs a transaction, with a screen recording for the step-2 and step-3 pitch. Expect My Ledger, Genuine Check and firmware updates to fail (no CCID on the dashboard); note that and move on.

### 5a. Building the DMK sample with the iOS module (worked 2026-11-08, up to signing)

```bash
export LANG=en_US.UTF-8   # CocoaPods needs it
cd ~/forks/device-sdk-ts && git checkout ios-ccid-transport
corepack enable pnpm && pnpm i && pnpm build:libs
cd apps/mobile/ios && pod install   # Homebrew CocoaPods 1.17; on "path name contains null byte", just rerun
U=00008140-00117D411A61801C; DD=~/ledger-ios-usb/build/DerivedData-dmk
xcodebuild -workspace mobile.xcworkspace -scheme mobile -configuration Release \
  -destination "platform=iOS,id=$U" -derivedDataPath "$DD" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM=Z93LAQCBJR CODE_SIGN_STYLE=Automatic \
  PRODUCT_BUNDLE_IDENTIFIER=com.xavierdmello.dmkmobile IPHONEOS_DEPLOYMENT_TARGET=15.1 build
xcrun devicectl device install app --device $U "$DD/Build/Products/Release-iphoneos/DMK RN sample.app"
xcrun devicectl device process launch --device $U com.xavierdmello.dmkmobile
```

- Release embeds the JS bundle, so no Metro is needed on the phone.
- A new bundle ID needs Xcode signed in to the Apple ID (Xcode → Settings → Accounts). Without it the build fails with `No Accounts`.
- A free team allows only a few app IDs per week, and 3 sideloaded apps per device.

### 5b. Ledger Live (Ledger Wallet) fork with USB on iOS (built 2026-11-08)

```bash
export LANG=en_US.UTF-8 NODE_OPTIONS=--max-old-space-size=8192
cd ~/forks/ledger-live && git checkout ios-ccid-transport
pnpm i --filter "live-mobile..."      # its postinstall pod step fails here; that's fine
pnpm build:llm:deps
cd apps/ledger-live-mobile/ios && pod install && git checkout Podfile.lock && cp Podfile.lock Pods/Manifest.lock
U=00008140-00117D411A61801C; DD=~/ledger-ios-usb/build/DerivedData-ll
xcodebuild -workspace ledgerlivemobile.xcworkspace -scheme ledgerlivemobile -configuration Release \
  -destination "platform=iOS,id=$U" -derivedDataPath "$DD" \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM=Z93LAQCBJR CODE_SIGN_STYLE=Automatic IPHONEOS_DEPLOYMENT_TARGET=16.4 \
  PRODUCT_BUNDLE_IDENTIFIER=com.xavierdmello.ledgerwallet \
  CODE_SIGN_ENTITLEMENTS=$HOME/ledger-ios-usb/ledger/ledger-live-free-team.entitlements build
xcrun devicectl device install app --device $U "$DD/Build/Products/Release-iphoneos/ledgerlivemobile.app"
```

- The unsigned build with `CODE_SIGNING_ALLOWED=NO` instead of the signing flags succeeded. The signed build needs Xcode signed in to the Apple ID.
- Pod targets set `CODE_SIGNING_ALLOWED=NO` themselves (Ledger's Podfile); only the app gets signed.
- In the app: Ethereum must be open on the Nano S Plus before it appears. My Ledger, Genuine Check and firmware updates won't work over CCID.

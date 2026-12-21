#!/usr/bin/env bash
# Build the unsigned SideStore IPA in a fresh copy of Ledger Live.
set -euo pipefail
cd "$(dirname "$0")/.."
REPO="$PWD"
mkdir -p build/dist
WORK=$(mktemp -d "$REPO/build/ios.XXXXXXXX")
python3 scripts/sources.py prepare ledger-live --out "$WORK"
LL="$WORK/ledger-live"
IOS="$LL/apps/ledger-live-mobile/ios"
ICONSET="$IOS/ledgerlivemobile/Images.xcassets/AppIcon.appiconset"
PLIST="$IOS/ledgerlivemobile/Info.plist"
OUT="$WORK"
DD="$OUT/DerivedData-llusb"

export LANG=en_US.UTF-8 NODE_OPTIONS=--max-old-space-size=8192

cd "$LL"
SKIP_BUNDLE_CHECK=1 npx -y pnpm@12.23.0 install --frozen-lockfile --filter "live-mobile..."
npx -y pnpm@12.23.0 build:llm:deps
cd "$IOS"
pod install --deployment

for f in "$ICONSET"/*.png; do
    px=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
    sips -s format png -z "$px" "$px" "$REPO/assets/icon.png" --out "$f" >/dev/null
done
/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Ledger USB" "$PLIST"

xcodebuild -workspace "$IOS/ledgerlivemobile.xcworkspace" -scheme ledgerlivemobile -configuration Release \
    -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$DD" \
    PRODUCT_BUNDLE_IDENTIFIER=com.xavierdmello.ledgerwalletusb IPHONEOS_DEPLOYMENT_TARGET=16.4 \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build

APP="$DD/Build/Products/Release-iphoneos/ledgerlivemobile.app"
mkdir "$OUT/Payload"
cp -R "$APP" "$OUT/Payload/"
# Give the unsigned SideStore package its own update version.
INFO="$OUT/Payload/ledgerlivemobile.app/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString 3.98.1" "$INFO"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion 382" "$INFO"
(cd "$OUT" && zip -qry LedgerWalletUSB.ipa Payload)
mv "$OUT/LedgerWalletUSB.ipa" "$REPO/build/dist/"
shasum -a 256 "$REPO/build/dist/LedgerWalletUSB.ipa"

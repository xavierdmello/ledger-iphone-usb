#!/usr/bin/env bash
# Builds "Ledger Wallet USB (unofficial)": Ledger Wallet from the ios-ccid-transport fork, with its own
# name and icon so it can't pass for Ledger's app. Output: build/LedgerWalletUSB.ipa, unsigned, for SideStore.
#
# Needs the fork set up first (once):
#   git clone -b ios-ccid-transport https://github.com/xavierdmello/ledger-live ~/forks/ledger-live
#   cd ~/forks/ledger-live && npx -y pnpm@12.23.0 i --filter "live-mobile..." && npx -y pnpm@12.23.0 build:llm:deps
#   cd apps/ledger-live-mobile/ios && pod install
#
# The name and icon are changed only for the build and put back afterwards, so the fork stays
# exactly what would be sent to Ledger.

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(dirname "$HERE")"
LL="${LEDGER_LIVE:-$HOME/forks/ledger-live}"
IOS="$LL/apps/ledger-live-mobile/ios"
ICONSET="$IOS/ledgerlivemobile/Images.xcassets/AppIcon.appiconset"
PLIST="$IOS/ledgerlivemobile/Info.plist"
OUT="$REPO/build"
DD="$OUT/DerivedData-llusb"

export LANG=en_US.UTF-8 NODE_OPTIONS=--max-old-space-size=8192

restore() { git -C "$IOS" checkout -- "ledgerlivemobile/Images.xcassets/AppIcon.appiconset" "ledgerlivemobile/Info.plist"; }
trap restore EXIT

# Our icon, at every size the icon set lists.
for f in "$ICONSET"/*.png; do
    px=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
    sips -s format png -z "$px" "$px" "$HERE/ledger-wallet-usb-icon.png" --out "$f" >/dev/null
done
/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName Ledger USB" "$PLIST"

xcodebuild -workspace "$IOS/ledgerlivemobile.xcworkspace" -scheme ledgerlivemobile -configuration Release \
    -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$DD" \
    PRODUCT_BUNDLE_IDENTIFIER=com.xavierdmello.ledgerwalletusb IPHONEOS_DEPLOYMENT_TARGET=16.4 \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build

APP="$DD/Build/Products/Release-iphoneos/ledgerlivemobile.app"
rm -rf "$OUT/Payload" "$OUT/LedgerWalletUSB.ipa"
mkdir -p "$OUT/Payload"
cp -R "$APP" "$OUT/Payload/"
(cd "$OUT" && zip -qry LedgerWalletUSB.ipa Payload && rm -rf Payload)
echo "Built $OUT/LedgerWalletUSB.ipa ($(stat -f %z "$OUT/LedgerWalletUSB.ipa") bytes)"
shasum -a 256 "$OUT/LedgerWalletUSB.ipa"

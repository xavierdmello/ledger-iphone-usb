#!/usr/bin/env bash
# Installs the USB-enabled Ethereum app on a Ledger Nano S Plus.
#
#   curl -fsSL https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/v1.0.1/scripts/install.sh -o install.sh
#
# What it does: downloads the prebuilt app from this repo's GitHub release, checks its SHA-256,
# sets up Ledger's own loader (ledgerblue) in a private Python environment, and loads the app.
# You approve every step on the Ledger. Never enter your recovery phrase into this script.
# Built from Ledger's public Ethereum app with the changes in patches/.

set -euo pipefail

VERSION="1.24.0"
RELEASE="https://github.com/xavierdmello/ledger-iphone-usb/releases/download/v1.0.1"
APDU_NAME="ethereum-usb-nanosp-$VERSION.apdu"
ELF_NAME="ethereum-usb-nanosp-$VERSION.elf"
APDU_SHA256="cfb620288877036d1dffe3a3bb273f7a985f2c314a6e7165a867e0ec7d4ce725"
ELF_SHA256="87a036e08f2f83531a65e21b7e428f385383090451b333a4b402d652b842fd58"
NANO_S_PLUS_TARGET="0x33100004"

HOME_DIR="${LEDGER_IPHONE_USB_HOME:-$HOME/.ledger-iphone-usb}"
VENV="$HOME_DIR/venv"

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
die() { printf '\n\033[31mError:\033[0m %s\n' "$*" >&2; exit 1; }

sha256() {
    if command -v shasum >/dev/null 2>&1; then shasum -a 256 "$1" | cut -d' ' -f1
    else sha256sum "$1" | cut -d' ' -f1; fi
}

case "${1:-}" in
    ""|--download-only) ;;
    *) die "Usage: bash install.sh [--download-only]" ;;
esac

OS="$(uname -s)"
case "$OS" in
    Darwin|Linux) ;;
    *) die "This script supports macOS and Linux." ;;
esac

command -v python3 >/dev/null 2>&1 || die "python3 is needed. On a Mac, run: xcode-select --install"
command -v curl >/dev/null 2>&1 || die "curl is needed."

if [ "${1:-}" != "--download-only" ] && pgrep -if "Ledger Live|Ledger Wallet" >/dev/null 2>&1; then
    die "Quit Ledger Wallet (Ledger Live) first: it keeps the Ledger busy."
fi

mkdir -p "$HOME_DIR"
cd "$HOME_DIR"

say "1/3  Downloading the Ethereum app ($VERSION, USB-enabled)"
curl -fL --progress-bar -o "$APDU_NAME" "$RELEASE/$APDU_NAME"
curl -fL --progress-bar -o "$ELF_NAME" "$RELEASE/$ELF_NAME"
[ "$(sha256 "$APDU_NAME")" = "$APDU_SHA256" ] || die "$APDU_NAME doesn't match its SHA-256. Not installing."
[ "$(sha256 "$ELF_NAME")" = "$ELF_SHA256" ] || die "$ELF_NAME doesn't match its SHA-256. Not installing."
echo "SHA-256 checked."
if [ "${1:-}" = "--download-only" ]; then
    echo "Verified files in $HOME_DIR"
    exit 0
fi

say "2/3  Setting up Ledger's loader (ledgerblue)"
if [ ! -x "$VENV/bin/python" ] || ! "$VENV/bin/python" -c "import ledgerblue" >/dev/null 2>&1; then
    rm -rf "$VENV"
    python3 -m venv "$VENV"
    PIP=("$VENV/bin/pip" install -q --disable-pip-version-check --no-deps)
    # Pinned versions, installed without their own dependencies: a plain "pip install ledgerblue"
    # tries to build newer pyobjc releases from source and fails on many Macs.
    "${PIP[@]}" ledgerblue==0.1.58 hidapi==0.15.0 ECPy==1.2.5 pycryptodomex==3.24.1 pycryptodome==4.3.0 \
        pyelftools==0.32 protobuf==5.29.6 future==1.0.0 python-u2flib-host==3.0.3 requests==2.32.5 \
        urllib3==2.6.3 idna==3.20 certifi==2026.10.23 charset-normalizer==3.5.2 websocket-client==1.9.0 \
        nfcpy==1.0.4 ndeflib==0.3.3 pyserial==3.5 libusb1==3.4.0 pyDes==2.0.1 \
        bleak==1.1.1 async-timeout==5.0.1 typing_extensions==4.16.0
    if [ "$OS" = "Darwin" ]; then
        "${PIP[@]}" pyobjc-core==11.1 pyobjc-framework-Cocoa==11.1 pyobjc-framework-CoreBluetooth==11.1 \
            pyobjc-framework-libdispatch==11.1
    else
        "$VENV/bin/pip" install -q --disable-pip-version-check dbus-fast
    fi
    "$VENV/bin/python" -c "import ledgerblue.runScript" || die "ledgerblue didn't install."
fi
echo "Ready."

say "3/3  Installing on the Ledger"
cat <<'EOF'
Plug in the Nano S Plus, unlock it, and stay on the dashboard (no app open).
On the Ledger, approve:
  - "Allow unsafe manager"
  - removing the current Ethereum app, if it asks
  - installing the new Ethereum app
EOF
if [ "$OS" = "Linux" ]; then
    echo "On Linux, the Ledger needs Ledger's udev rules: https://github.com/LedgerHQ/udev-rules"
fi
if [ -r /dev/tty ]; then
    printf '\nPress Return when the Ledger is ready... '
    read -r _ </dev/tty
fi

"$VENV/bin/python" -m ledgerblue.runScript --targetId "$NANO_S_PLUS_TARGET" --scp \
    --fileName "$APDU_NAME" --elfFile "$ELF_NAME" \
    || die "Install failed. Check the Ledger is unlocked, on the dashboard, and that you approved each step."

say "Done."
cat <<'EOF'
Open Ethereum on the Ledger. It will say the app is not genuine: that's expected for an app
Ledger didn't sign. Then plug the Ledger into your iPhone and open Ledger USB.

Don't let Ledger Wallet's My Ledger "update" Ethereum: that puts back the official app, without USB.
EOF

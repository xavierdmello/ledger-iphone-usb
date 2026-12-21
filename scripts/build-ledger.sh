#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
image=$(python3 -c 'import json; print(json.load(open("versions.json"))["builder"])')
mkdir -p build
work=$(mktemp -d "$PWD/build/nanosp.XXXXXXXX")
python3 scripts/sources.py prepare app-ethereum ledger-secure-sdk --out "$work"
# Generate the home icon before Make enumerates glyphs, as in the release.
docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -e BOLOS_SDK=/sdk \
    -v "$work/ledger-secure-sdk:/sdk" -v "$work/app-ethereum:/app" -w /app \
    "$image" bash -ec 'make TARGET=nanos2 build/nanos2/gen_src/glyphs.h
        make TARGET=nanos2 clean
        make TARGET=nanos2 -j8'
mkdir -p build/dist
for ext in apdu elf; do
    cp "$work/app-ethereum/bin/app.$ext" "build/dist/ethereum-usb-nanosp-1.24.0.$ext"
done
shasum -a 256 build/dist/ethereum-usb-nanosp-1.24.0.{apdu,elf}

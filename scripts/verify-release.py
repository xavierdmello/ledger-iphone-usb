#!/usr/bin/env python3
"""Check release assets against the installer and SideStore metadata."""
import hashlib
import json
import plistlib
from install import FILES, check_install_commands
import sys
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
dist = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "build/dist"
tag = sys.argv[2] if len(sys.argv) > 2 else dist.name
RELEASES = "https://github.com/xavierdmello/ledger-iphone-usb/releases/download"
app = json.loads((root / "source.json").read_text())["apps"][0]
checksums = []


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def check(name, expected):
    digest = hashlib.sha256((dist / name).read_bytes()).hexdigest()
    require(digest == expected, f"{name}: unexpected SHA-256 {digest}")
    checksums.append(f"{digest}  {name}")


check("install.py", hashlib.sha256((root / "scripts/install.py").read_bytes()).hexdigest())
for name, digest in FILES.items():
    check(name, digest)

check_install_commands((dist / "ethereum.apdu").read_bytes())
ipa = dist / "LedgerWalletUSB.ipa"
check(ipa.name, json.loads((root / "versions.json").read_text())["ipaSha256"])
with zipfile.ZipFile(ipa) as archive:
    require(archive.testzip() is None, "Damaged IPA")
    info = plistlib.loads(archive.read("Payload/ledgerlivemobile.app/Info.plist"))
require(info["CFBundleIdentifier"] == app["bundleIdentifier"], "Wrong app")
require(info["MinimumOSVersion"] == app["versions"][0]["minOSVersion"], "Wrong iOS version")
for entry in (app, app["versions"][0]):
    require(entry["size"] == ipa.stat().st_size, "Wrong IPA size")
    require(entry["version"] == info["CFBundleShortVersionString"], "Wrong app version")
    require(entry["downloadURL"] == f"{RELEASES}/{tag}/{ipa.name}", "Wrong URL")
print("\n".join(checksums))

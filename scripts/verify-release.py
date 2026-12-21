#!/usr/bin/env python3
"""Check the three release files against the installer and SideStore metadata."""
import hashlib
import json
import plistlib
import re
import sys
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
dist = Path(sys.argv[1]) if len(sys.argv) > 1 else root / "build/dist"
app = json.loads((root / "source.json").read_text())["apps"][0]
installer = (root / "scripts/install.sh").read_text()
values = dict(re.findall(r'^([A-Z0-9_]+)="([^"]+)"$', installer, re.M))
checksums = []


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def check(name, expected):
    digest = hashlib.sha256((dist / name).read_bytes()).hexdigest()
    require(digest == expected, f"{name}: unexpected SHA-256 {digest}")
    checksums.append(f"{digest}  {name}")


for ext in ("apdu", "elf"):
    check(f"ethereum-usb-nanosp-{values['VERSION']}.{ext}", values[ext.upper() + "_SHA256"])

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
    require(entry["downloadURL"] == values["RELEASE"] + "/" + ipa.name, "Wrong URL")
print("\n".join(checksums))

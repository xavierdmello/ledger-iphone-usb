#!/usr/bin/env python3
"""Install the USB-enabled Ethereum app on a Ledger Nano S Plus."""
import argparse
import hashlib
import os
from pathlib import Path
import platform
import subprocess
import sys
import tempfile
import urllib.request
import venv

RELEASE = "https://github.com/xavierdmello/ledger-iphone-usb/releases/download/v1.0.1"
FILES = {
    "ethereum-usb-nanosp-1.24.0.apdu": "cfb620288877036d1dffe3a3bb273f7a985f2c314a6e7165a867e0ec7d4ce725",
    "ethereum-usb-nanosp-1.24.0.elf": "87a036e08f2f83531a65e21b7e428f385383090451b333a4b402d652b842fd58",
}
LOADER = ["ledgerblue==0.1.58", "hidapi==0.15.0", "bleak==1.1.1"]


def download(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for name, expected in FILES.items():
        with urllib.request.urlopen(f"{RELEASE}/{name}", timeout=60) as response:
            data = response.read(2_000_000)
        if hashlib.sha256(data).hexdigest() != expected:
            raise SystemExit(f"SHA-256 mismatch for {name}. Installation stopped.")
        with tempfile.NamedTemporaryFile(dir=folder, delete=False) as temp:
            temp.write(data)
        os.replace(temp.name, folder / name)
    print(f"Verified both files in {folder}")


def wallet_open():
    if os.name == "nt":
        command = ["tasklist", "/fo", "csv", "/nh"]
    else:
        command = ["ps", "-A", "-o", "comm="]
    processes = subprocess.check_output(command).lower()
    return any(name in processes for name in (b"ledger live", b"ledger wallet"))


def setup_loader(folder):
    print("Setting up Ledger's loader in a temporary Python environment...", flush=True)
    venv.create(folder, with_pip=True)
    python = folder / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
    subprocess.run([python, "-I", "-m", "pip", "install", "--disable-pip-version-check",
                    "--quiet", "--prefer-binary", *LOADER], check=True)
    loader = [python, "-I", "-m", "ledgerblue.runScript"]
    # The loader imports its USB dependencies before handling --help.
    subprocess.run([*loader, "--help"], stdout=subprocess.DEVNULL, check=True)
    return loader


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--download-only", action="store_true", help="Verify downloads and exit")
    modes.add_argument("--check", action="store_true", help="Test downloads and loader without a device")
    args = parser.parse_args()
    if platform.system() not in ("Darwin", "Linux", "Windows"):
        parser.error("Use Windows, macOS or Linux.")
    if args.download_only:
        download(Path(os.environ.get("LEDGER_IPHONE_USB_HOME", Path.home() / ".ledger-iphone-usb")))
        return
    if not args.check and wallet_open():
        raise SystemExit("Quit Ledger Live or Ledger Wallet and try again.")

    with tempfile.TemporaryDirectory() as directory:
        work = Path(directory)
        loader = setup_loader(work / "venv")
        download(work)
        if args.check:
            print("Ledger loader ready. No device accessed.")
            return
        print("This replaces the official Ethereum app with an unofficial build.")
        print("Unlock the Nano S Plus and leave it on the dashboard with no app open.")
        if sys.platform == "linux":
            print("Linux USB permissions: https://github.com/LedgerHQ/udev-rules")
        input("Press Enter to continue, or Ctrl+C to cancel. ")
        print("Review the manager, removal and installation prompts on your Ledger.", flush=True)
        apdu, elf = FILES
        subprocess.run([*loader, "--targetId", "0x33100004", "--scp",
                        "--fileName", work / apdu, "--elfFile", work / elf], check=True)
    print("Open Ethereum on your Ledger, then connect it to your iPhone and open Ledger USB.")


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        sys.exit("Cancelled.")
    except (OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Installation stopped. {exc}")

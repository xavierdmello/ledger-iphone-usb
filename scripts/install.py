#!/usr/bin/env python3
"""Install the Ethereum USB app on a Ledger Nano S Plus."""
import argparse
import hashlib
import os
from pathlib import Path
import platform
import struct
import subprocess
import sys
import tempfile
import urllib.request
import venv

RELEASE = "https://github.com/xavierdmello/ledger-iphone-usb/releases/download/v1.1.0"
FILES = {
    "ethereum.apdu": "119850748a28f6acc3fcfcc032c9230ace77add8325ff7d7fd9de617feed0d10",
    "ethereum.elf": "24cc4360d996d05b7b27e2992562697cde607249119d07cb135291a20bf57fe8",
}
LOADER = ["ledgerblue==0.1.58", "hidapi==0.15.0", "bleak==1.1.1"]


def check_install_commands(data):
    """Only accept this loader's create, segment and commit sequence."""
    commands = []
    for line in data.splitlines():
        frame = bytes.fromhex(line.decode("ascii"))
        if len(frame) < 6 or frame[:4] != bytes.fromhex("e0000000") or frame[4] != len(frame) - 5:
            raise ValueError("Unexpected loader frame")
        if frame[5] not in (5, 6, 7, 8, 9, 11):
            raise ValueError("Unexpected loader command, refusing installation")
        commands.append(frame[5:])
    if (not commands or len(commands[0]) != 22 or commands[0][0] != 11
            or commands[-1] != bytes([9]) or any(c[0] in (9, 11) for c in commands[1:-1])):
        raise ValueError("Expected a single app installation")
    _, code, storage, params, _, _ = struct.unpack(">BIIIII", commands[0][1:])
    payload = bytearray()
    base = None
    for cmd in commands[1:-1]:
        if cmd[0] == 5:
            base = int.from_bytes(cmd[1:], "big")
            if len(cmd) != 5 or base != len(payload):
                raise ValueError("Unexpected segment")
        elif cmd[0] == 6:
            if base is None or len(cmd) < 4 or base + int.from_bytes(cmd[1:3], "big") != len(payload):
                raise ValueError("Unexpected offset")
            payload.extend(cmd[3:])
    if len(payload) != code + storage + params or not params:
        raise ValueError("Unexpected installation size")
    if not payload[-params:].startswith(bytes([1, 12]) + b"Ethereum USB"):
        raise ValueError("Expected Ethereum USB")


def download(folder):
    folder.mkdir(parents=True, exist_ok=True)
    for name, expected in FILES.items():
        with urllib.request.urlopen(f"{RELEASE}/{name}", timeout=60) as response:
            data = response.read(2_000_000)
        if hashlib.sha256(data).hexdigest() != expected:
            raise SystemExit(f"SHA-256 mismatch for {name}. Installation stopped.")
        if name.endswith(".apdu"):
            check_install_commands(data)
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
        download(work)
        loader = setup_loader(work / "venv")
        if args.check:
            print("Ledger loader ready. No device accessed.")
            return
        print("Installing Ethereum USB. Cancel if the device asks to remove any app.")
        print("Unlock the Nano S Plus and leave it on the dashboard with no app open.")
        if sys.platform == "linux":
            print("Linux USB permissions: https://github.com/LedgerHQ/udev-rules")
        input("Press Enter to continue, or Ctrl+C to cancel. ")
        print("Review the manager and installation prompts on your Ledger.", flush=True)
        apdu, elf = FILES
        subprocess.run([*loader, "--targetId", "0x33100004", "--scp",
                        "--fileName", work / apdu, "--elfFile", work / elf], check=True)
    print("Open Ethereum USB on your Ledger, then connect it to your iPhone and open Ledger USB.")


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        sys.exit("Cancelled.")
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Installation stopped. {exc}")

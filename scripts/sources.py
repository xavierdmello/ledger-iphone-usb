#!/usr/bin/env python3
"""Refresh patches from forks or prepare independent LedgerHQ source trees."""
import argparse
import hashlib
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "versions.json"
PATCHES = ROOT / "patches"


def git(path, *args, data=None):
    return subprocess.run(["git", "-C", str(path), *args], input=data,
                          stdout=subprocess.PIPE, check=True).stdout


def refresh(name, spec, forks):
    repo = forks / name
    tip = git(repo, "rev-parse", "HEAD").decode().strip()
    if git(repo, "branch", "--show-current").strip() != b"ios-ccid-transport":
        raise SystemExit(f"{repo}: expected ios-ccid-transport")
    dirty = git(repo, "status", "--porcelain").decode().splitlines()
    if dirty:
        raise SystemExit(f"Commit changes in {repo} first: {dirty}")
    base = spec["forkBase"]
    git(repo, "merge-base", "--is-ancestor", base, tip)
    patch = git(repo, "diff", "--no-ext-diff", "--binary", "--full-index",
                base, tip, "--")
    if not patch:
        raise SystemExit(f"Empty patch for {name}")
    spec.update(forkCommit=tip, sha256=hashlib.sha256(patch).hexdigest())
    return patch


def checkout(dest, name, spec, patch, local=None):
    if hashlib.sha256(patch).hexdigest() != spec["sha256"]:
        raise SystemExit(f"{name}: patch checksum mismatch")
    dest.mkdir(parents=True)
    git(dest, "init", "-q")
    base = spec["upstream"]
    if local:
        objects = git(local, "rev-parse", "--absolute-git-dir").decode().strip()
        (dest / ".git/objects/info/alternates").write_text(objects + "/objects\n")
    else:
        ref = base
        if "tag" in spec:
            tag = "refs/tags/" + spec["tag"]
            ref = f"{tag}:{tag}"
        git(dest, "fetch", "--depth=1", f"https://github.com/LedgerHQ/{name}.git", ref)
        if git(dest, "rev-parse", "FETCH_HEAD^{commit}").decode().strip() != base:
            raise SystemExit(f"{name}: upstream revision changed")
    git(dest, "checkout", "-q", "--detach", base)
    git(dest, "apply", "--index", "--whitespace=nowarn", "-", data=patch)
    extra = PATCHES / "ethereum-usb" / (name + ".patch")
    if extra.exists():
        git(dest, "apply", "--index", "--whitespace=nowarn", "-", data=extra.read_bytes())
    if name == "app-ethereum" and not local:
        git(dest, "submodule", "update", "--init", "--recursive", "ethereum-plugin-sdk")
    print(f"{name}: applied to {base[:12]}", flush=True)


def check_transport(sdk, wallet):
    """The wallet ships the native files through a nested pnpm patch."""
    package = sdk / "packages/transport/rn-hid"
    patches = list((wallet / "patches").glob("*device-transport-kit-react-native-hid@*.patch"))
    if len(patches) != 1:
        raise SystemExit("Expected one React Native HID package patch in Ledger Live")
    with tempfile.TemporaryDirectory() as temp:
        dest = Path(temp)
        git(dest, "apply", "--include=ios/*", "--include=*.podspec",
            "--whitespace=nowarn", "-", data=patches[0].read_bytes())

        def native_files(folder):
            files = list(folder.glob("*.podspec")) + list(folder.glob("ios/**/*"))
            return {p.relative_to(folder): p.read_bytes() for p in files if p.is_file()}

        if not native_files(dest) or native_files(dest) != native_files(package):
            raise SystemExit("Update Ledger Live’s pnpm patch to match the SDK native files")
        print("Wallet and SDK native files match", flush=True)


def main():
    manifest = json.loads(MANIFEST.read_text())
    sources = manifest["sources"]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["sync", "prepare", "check"])
    parser.add_argument("names", nargs="*")
    parser.add_argument("--forks", type=Path, default=Path.home() / "forks")
    parser.add_argument("--out", type=Path, default=ROOT / "build/sources")
    args = parser.parse_args()
    names = args.names or list(sources)
    if set(names) - sources.keys():
        parser.error("Unknown project. Choose from " + ", ".join(sources))
    updated = {}
    with tempfile.TemporaryDirectory() as temp:
        folder = args.out if args.action == "prepare" else Path(temp)
        for name in names:
            spec = sources[name]
            file = PATCHES / (name + ".patch")
            dest = folder / name
            if dest.exists():
                parser.error(f"{dest} exists. Choose a fresh --out directory.")
            if args.action == "sync":
                patch = updated[file] = refresh(name, spec, args.forks)
            else:
                patch = file.read_bytes()
            local = None if args.action == "prepare" else args.forks / name
            checkout(dest, name, spec, patch, local)
        if "device-sdk-ts" in names and "ledger-live" in names:
            check_transport(folder / "device-sdk-ts", folder / "ledger-live")
    if updated:
        for file, patch in updated.items():
            file.write_bytes(patch)
        MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()

"""Run after scripts/build-ledger.sh with python3 -m unittest discover -s tests."""
from pathlib import Path
import unittest
import os
from scripts.install import check_install_commands

APDU = Path(os.environ.get("DIST", Path(__file__).resolve().parents[1] / "build/dist")) / "ethereum.apdu"


class DevicePackageTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = APDU.read_bytes()

    def test_compiled_package(self):
        check_install_commands(self.plan)

    def test_delete_by_name_or_hash(self):
        for data in (b"\x0c\x08Ethereum", b"\x15" + bytes(32)):
            frame = bytes.fromhex("e0000000") + bytes([len(data)]) + data
            with self.assertRaisesRegex(ValueError, "Unexpected loader command"):
                check_install_commands(frame.hex().encode() + b"\n" + self.plan)

    def test_changed_name(self):
        wrong = self.plan.replace(b"Ethereum USB".hex().encode(), b"Ethereum BAD".hex().encode())
        with self.assertRaisesRegex(ValueError, "Expected Ethereum USB"):
            check_install_commands(wrong)

    def test_missing_commit(self):
        with self.assertRaises(ValueError):
            check_install_commands(b"\n".join(self.plan.splitlines()[:-1]))

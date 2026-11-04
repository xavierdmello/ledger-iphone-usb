"""UNTESTED reference code. Mac/Linux CCID check via PC/SC (pyscard).

    python3 -m pip install pyscard
    python3 snippets/ccid-probe/mac_probe.py [APDU_HEX ...]

Ledger must be plugged in, unlocked, with a CCID-enabled app open (e.g. Ledger's OpenPGP app).
Note: pyscard does not auto-handle 61xx GET RESPONSE; raw status words are printed.
"""
import sys

from smartcard.System import readers
from smartcard.util import toBytes, toHexString

apdus = sys.argv[1:] or ["00A4040006D27600012401", "B0010000"]

rs = readers()
print("readers:", rs)
if not rs:
    sys.exit("no PC/SC readers found")

reader = next((r for r in rs if "ledger" in str(r).lower()), rs[0])
print("using:", reader)
conn = reader.createConnection()
conn.connect()
print("ATR:", toHexString(conn.getATR()))

for apdu in apdus:
    data, sw1, sw2 = conn.transmit(toBytes(apdu))
    print(f"> {apdu}\n< {toHexString(data).replace(' ', '')} {sw1:02X}{sw2:02X}")

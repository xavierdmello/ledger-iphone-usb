# Protocol & byte-level reference

Confidence tags as in [`RESEARCH.md`](RESEARCH.md): [V] verified from source, [S] secondary, [K] prior knowledge, [?] unverified.

---

## 1. APDU basics (ISO 7816-4)

```
Command:  CLA INS P1 P2 [Lc data…] [Le]
Response: [data…] SW1 SW2          (9000 = success)
```

| Status word | Meaning (Ledger usage) |
|---|---|
| `9000` | OK |
| `6985` | User rejected / conditions not satisfied |
| `6982` | Security status not satisfied (e.g. locked device) |
| `6A80` | Invalid data |
| `6D00` | INS not supported (e.g. app-specific command while on dashboard / wrong app) |
| `6E00` | CLA not supported (wrong app open) |
| `5515` | Device locked (Ledger-specific) [K] |
| `6511` / `6E01` | App not open / wrong app (Ledger-specific variants) [K] |

Ledger CLAs: `E0` app commands (ETH, BOLOS); `B0` SDK default commands; `E1` Bitcoin (new protocol). OpenPGP uses ISO CLA `00`.

---

## 2. Useful APDUs for the 0→1

| Purpose | APDU (hex) | Expected response |
|---|---|---|
| **Universal hello** — app name + version (handled by SDK for *any* app unless `HAVE_BOLOS_NO_DEFAULT_APDU`) [V] | `B0010000` | `01` + nameLen + name + verLen + version + flagsLen + flags + `9000` [K format] |
| **SELECT OpenPGP applet** (OpenPGP app smoke test) | `00A4040006D27600012401` | `9000` (possibly with FCI data) [K] |
| OpenPGP GET DATA: application ID | `00CA004F00` | AID bytes + `9000` [K] |
| **OpenPGP button-wait test** (VERIFY PW1 by on-device confirm; after SELECT, in default Confirm-only PIN mode) | `EF20008100` | No reply until a button choice: Yes `9000`, No `6985` [V code] |
| **ETH get address**, m/44'/60'/0'/0/0, **no** on-device display | `E002000015058000002C8000003C800000000000000000000000` | see §2.1 |
| **ETH get address**, same path, **display + confirm on device** | `E002010015058000002C8000003C800000000000000000000000` | same, after button press (or `6985` on reject) |
| Ledger "exit app" (default APDU) | `B0A70000` | app exits to dashboard [V INS exists] |

Hex strings above were generated/checked programmatically. [V]

### 2.1 ETH get address (`E0 02`) [K]

```
Request:  E0 02 P1 P2 Lc | n | path[0] … path[n-1]   (each u32 BE; hardened = | 0x80000000)
          P1: 00 = silent, 01 = display & ask confirmation
          P2: 00 = no chain code, 01 = return chain code
Response: pubKeyLen(1)=0x41 | uncompressed pubkey(65) | addrLen(1)=0x28 | address as 40 ASCII hex chars | [chainCode(32) if P2=01] | 9000
```

Path m/44'/60'/0'/0/0 → `05 8000002C 8000003C 80000000 00000000 00000000` (Lc = 0x15).

### 2.1a ETH sign transaction (`E0 04`) [V] (`app-ethereum/doc/apdu.md`)

```
E0 04 P1 P2 Lc data
P1: 00 = first block, 80 = following blocks
P2: 00 = process & start flow, 01 = store only, 02 = start flow (no data)
First block: n | path[0..n-1] (u32 BE) | RLP chunk
Next blocks: RLP chunk (at most 255 bytes of data per APDU)
Response: v(1) | r(32) | s(32) | SW
```

The RLP is the unsigned transaction without v/r/s: legacy, Type 2 (EIP-1559) or Type 4 (EIP-7702). The Ledger stays silent during review, so this has the same CCID wait risk as `E0 02 01`.

### 2.2 BIP44 path encoding (general)

`m / 44' / coin' / account' / change / index` — each element u32 big-endian, hardened elements OR'd with `0x80000000`. ETH coin type = 60 (`0x3C`); BTC = 0.

---

## 3. Ledger USB HID framing (what Ledger Live on Mac uses) [K]

64-byte HID reports (Windows hidapi prepends a report ID `00`):

```
First packet:  0101 | 05 | seq=0000 | totalLen(2, BE) | data … (pad to 64 with 00)
Next packets:  0101 | 05 | seq=0001… | data …
```

- Channel `0x0101`, tag `0x05`, sequence index big-endian.
- Same framing used on the WebUSB vendor interface (relevant for jailbreak/TrollStore libusb route).
- Python: `ledgerblue` (`getDongle()`), JS: `@ledgerhq/hw-transport-node-hid`, both do this framing.

---

## 4. Ledger BLE (Nano X) — for the "fake Nano X" bridge [V unless noted]

| Characteristic | UUID |
|---|---|
| Service | `13d63400-2c97-0004-0000-4c6564676572` |
| Notify (device → host) | `13d63400-2c97-0004-0001-4c6564676572` |
| Write (host → device) | `13d63400-2c97-0004-0002-4c6564676572` |
| Write without response | `13d63400-2c97-0004-0003-4c6564676572` [K] |
| Stax service | `13d63400-2c97-6004-0000-4c6564676572` [K] |
| Flex service | `13d63400-2c97-3004-0000-4c6564676572` [K] |

(`4c6564676572` = ASCII "Ledger".)

Framing — **no channel prefix** (contrast with USB HID):

```
First fragment:  tag | seq=0000 | totalLen(2, BE) | payload…
Continuation:    tag | seq(2, BE) | payload…
```

| Tag | Meaning |
|---|---|
| `05` | APDU |
| `08` | MTU query: host writes `08 0000 0000`-style frame; device replies (framed, tag 08) with MTU byte |
| `00` | Version |
| `01` | Init |
| `02` | Echo |
| `0E` | Error (fake_nano_x.py convention) |

At 20-byte fragments: first frame carries 15 payload bytes, continuations 17.

---

## 5. Ledger Live HTTP-proxy device protocol [V]

From `libs/live-dmk-mobile/src/transport/HttpProxyDmkTransport.ts`:

```
POST {url}                         Content-Type: application/json
  body: {"apduHex": "e001000000"}
  200:  {"data": "<hex response incl. SW>"}     or   {"error": "<message>"}

GET  {url}/metadata                (optional; older proxies lack it)
  200:  {"deviceModelId": "nanoSP"}            # any LedgerDeviceModelId: nanoS, nanoSP, nanoX, stax, europa…
```

- URL entered in-app as `IP[:port]` (default **8435**) → stored as `httpdebug|ws://IP:PORT` → normalized `ws://`→`http://`.
- Transport only registered in `__DEV__` builds (see RESEARCH §4).
- Reference server: `hw-http-proxy-devserver` (express + ws + node-hid).

---

## 6. CCID (USB smart card) — Ledger legacy descriptor [V]

```
Interface: bLength 09, bDescriptorType 04, bNumEndpoints 02, bInterfaceClass 0B (CCID), SubClass 00, Protocol 00
CCID class descriptor (0x36 bytes, type 0x21):
  bcdCCID            0x0110
  bMaxSlotIndex      0x00
  bVoltageSupport    0x03       (5V | 3V)
  dwProtocols        0x00000001 (T=0)
  dwDefaultClock     0x00000E10 (3600 kHz)    dwMaximumClock 0x00000E10
  bNumClockSupported 0x00
  dwDataRate         0x000025CD (9677 bps)    dwMaxDataRate  0x000025CD
  bNumDataRatesSupported 0x00
  dwMaxIFSD          0x00000000
  dwSynchProtocols   0x00000000
  dwMechanical       0x00000000
  dwFeatures         0x000206BA = 0x2 auto ATR params | 0x8 auto voltage | 0x10 auto clock | 0x20 auto baud
                                   | 0x80 auto PPS | 0x200 NAD | 0x400 auto IFSD | 0x20000 SHORT APDU LEVEL EXCHANGE
Config: bmAttributes 0xC0 (bus powered), MaxPower 0x32 (100 mA)
```

Knobs to turn if iOS rejects the reader: exchange level (TPDU `0x10000` / short APDU `0x20000` / extended APDU `0x40000`), voltage/clock fields, protocols (T=1), VID/PID (current SDK override). Host-side CCID messages are `PC_to_RDR_XfrBlock` / `RDR_to_PC_DataBlock` carrying the APDU verbatim at APDU level. [K]

---

## 7. iOS CryptoTokenKit call sequence [V shape from shipping code]

```swift
guard let mgr = TKSmartCardSlotManager.default else { /* nil → entitlement? */ }
mgr.slotNames                                  // [String]; KVO-observable
let slot = mgr.slotNamed(name)                 // TKSmartCardSlot?; slot.state == .validCard
let card = slot.makeSmartCard()                // TKSmartCard?
try await card.beginSession()                  // Bool
let resp = try await card.transmit(apduData)   // Data incl. SW1 SW2
card.endSession()
```

`TKSmartCardSlot.State` raw values: 0 missing, 1 empty, 2 probing, 3 muteCard, 4 validCard. [K]

---

## 8. WebAuthn/U2F tunnel (historical; dead for stock apps) [V]

```js
navigator.credentials.get({ publicKey: {
  challenge: new Uint8Array(32),
  allowCredentials: [{ type: "public-key", id: wrapApdu(apdu, scrambleKey) }]   // XOR with key
}}).then(r => r.response.signature)   // = APDU response
```

Scramble keys: `"BTC"`, `"B0L0S"` (dashboard), `"w0w"` (ETH). Required `HAVE_IO_U2F` + `U2F_PROXY_MAGIC` in the app — absent from current SDK/app-ethereum.

---

## 9. Proposed encodings for other tunnels (not implemented)

- **MIDI SysEx:** `F0 7D <7-bit packed APDU> F7` (0x7D = non-commercial manufacturer ID); pack 7 bytes → 8 (MSB byte first) or similar; add a 1-byte message type + sequence for chunking. [K]
- **PTP:** minimal responder (GetDeviceInfo, OpenSession, CloseSession, GetStorageIDs → empty) + vendor opcode `0x9xxx`: data-out phase = APDU, data-in phase = response. iOS side: `requestSendPTPCommand` (needs `NSCameraUsageDescription` + `requestControlAuthorization`). [K/V gates]
- **HID keyboard back-channel:** Caps/Num/Scroll-lock LED output report bits (3 bits/report) for phone→device. [K]

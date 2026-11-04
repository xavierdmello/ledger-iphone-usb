// LedgerProbe — iOS CCID probe for the ledger-ios-usb experiments (E2/E3/E4 ran this app).
// Buttons 5/6: build a legacy EIP-155 Sepolia transfer (editable recipient/amount, auto
// nonce/gasPrice/balance via public RPC), sign it on the Ledger (E0 04, PROTOCOLS §2.1a),
// then broadcast it. The "CCID waiting… X s" counter is a local stopwatch for the open request;
// the Ledger sends no time extensions, so silence fails at about 5 s (EXPERIMENTS E1b, E2b).
// Docs: docs/PLAN.md, docs/EXPERIMENTS.md, docs/PROTOCOLS.md.

import SwiftUI
import CryptoTokenKit

struct ContentView: View {
    @State private var log = ""
    @State private var recipient = "0xc45c38f6185080E1DCcf3B75bcd015dB93CF0E3D"
    @State private var amount = "0.001"
    @State private var busy = false
    @State private var waitingStart: Date?
    @State private var signed: SignedTx?
    @State private var txHash: String?

    static let chainId: UInt64 = 11155111  // Sepolia
    static let gasLimit: UInt64 = 21000
    static let rpcURL = URL(string: "https://ethereum-sepolia-rpc.publicnode.com")!
    static let pathBytes: [UInt8] = [0x05,
        0x80,0x00,0x00,0x2C,  // 44'
        0x80,0x00,0x00,0x3C,  // 60'
        0x80,0x00,0x00,0x00,  // 0'
        0x00,0x00,0x00,0x00,  // 0
        0x00,0x00,0x00,0x00]  // 0

    struct SignedTx {
        let from: String
        let nonce: UInt64, gasPrice: UInt64, gasLimit: UInt64
        let to: [UInt8], value: [UInt8]
        let v: UInt64, r: [UInt8], s: [UInt8]
        var rawHex: String {
            let items = [ContentView.minimal(nonce), ContentView.minimal(gasPrice), ContentView.minimal(gasLimit),
                         to, value, [], ContentView.minimal(v), r, s]
            return ContentView.hex(ContentView.rlpList(items))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
            Button("1. List readers") { listReaders() }
            Button("2. Probe (SELECT OpenPGP + app version)") {
                Task { await send(["00A4040006D27600012401", "B0010000"]) }
            }
            Button("Button-wait test (OpenPGP): Confirm PIN, then choose No") {
                Task { await send(["00A4040006D27600012401", "EF20008100"]) }
            }
            Button("3. ETH address m/44'/60'/0'/0/0 (silent)") {
                Task { await send(["E002000015058000002C8000003C800000000000000000000000"]) }
            }
            Button("4. ETH address (confirm on device)") {
                Task { await send(["E002010015058000002C8000003C800000000000000000000000"]) }
            }

            Divider()
            Text("Sepolia transfer · legacy EIP-155 · gas 21000 · nonce/fees auto")
                .font(.footnote).foregroundColor(.secondary)
            TextField("Recipient 0x…", text: $recipient)
                .font(.system(.footnote, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("Amount in ETH", text: $amount)
                .font(.system(.footnote, design: .monospaced))
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("5. Sign Sepolia transfer (confirm on device)") {
                Task { await signSepolia() }
            }
            Button("6. Broadcast last signed tx") {
                Task { await broadcast() }
            }
            if let txHash {
                Link("tx on sepolia.etherscan.io", destination: URL(string: "https://sepolia.etherscan.io/tx/\(txHash)")!)
            }
            if waitingStart != nil {
                TimelineView(.periodic(from: .now, by: 0.1)) { tl in
                    if let ws = waitingStart {
                        Text(String(format: "CCID waiting… %.1f s", tl.date.timeIntervalSince(ws)))
                            .font(.footnote.monospacedDigit()).foregroundColor(.orange)
                    }
                }
            }
            Button("Clear") { log = ""; signed = nil; txHash = nil }
            }
            .disabled(busy)
            ScrollView {
                Text(log)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
    }

    private func say(_ s: String) { log += s + "\n" }

    private func listReaders() {
        guard let mgr = TKSmartCardSlotManager.default else {
            say("TKSmartCardSlotManager.default == nil (entitlement? unsupported?)")
            return
        }
        say("slots: \(mgr.slotNames)")
        for name in mgr.slotNames {
            // state raw values: 0 missing, 1 empty, 2 probing, 3 muteCard, 4 validCard
            let state = mgr.slotNamed(name)?.state.rawValue ?? -1
            say("  \(name) state=\(state)")
        }
    }

    private func send(_ apdus: [String]) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        guard let mgr = TKSmartCardSlotManager.default else { say("slot manager nil"); return }
        guard let name = mgr.slotNames.first else { say("no readers"); return }
        guard let slot = mgr.slotNamed(name) else { say("slot \(name) unavailable"); return }
        guard let card = slot.makeSmartCard() else { say("no card in slot \(name) (state=\(slot.state.rawValue))"); return }
        do {
            guard try await card.beginSession() else { say("beginSession refused"); return }
            defer { card.endSession() }
            for apdu in apdus {
                let start = Date()
                say("> \(apdu)")
                waitingStart = start
                let resp: Data
                do {
                    resp = try await card.transmit(Data(hex: apdu))
                } catch {
                    waitingStart = nil
                    let ms = Int(Date().timeIntervalSince(start) * 1000)
                    say("TRANSMIT ERROR after \(ms) ms: \(error)")
                    return
                }
                waitingStart = nil
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                say("< \(resp.hex)  (\(ms) ms)")
                if apdu.hasPrefix("E002"), let addr = Self.ethAddress(from: resp) { say("  address: 0x\(addr)") }
            }
        } catch {
            say("error: \(error)")
        }
    }

    /// One APDU inside its own CCID session, with the live wait counter. nil = logged failure.
    private func transmitOne(_ apdu: String) async -> Data? {
        guard let mgr = TKSmartCardSlotManager.default else { say("slot manager nil"); return nil }
        guard let name = mgr.slotNames.first else { say("no readers — reopen the Ethereum app on the Ledger, then retry"); return nil }
        guard let slot = mgr.slotNamed(name) else { say("slot \(name) unavailable"); return nil }
        guard let card = slot.makeSmartCard() else { say("no card in slot \(name) (state=\(slot.state.rawValue)) — reopen the Ethereum app on the Ledger"); return nil }
        do {
            guard try await card.beginSession() else { say("beginSession refused"); return nil }
        } catch {
            say("beginSession error: \(error)")
            return nil
        }
        defer { card.endSession() }
        let start = Date()
        say("> \(apdu)")
        waitingStart = start
        defer { waitingStart = nil }
        do {
            let resp = try await card.transmit(Data(hex: apdu))
            say("< \(resp.hex)  (\(Int(Date().timeIntervalSince(start) * 1000)) ms)")
            return resp
        } catch {
            say("TRANSMIT ERROR after \(Int(Date().timeIntervalSince(start) * 1000)) ms: \(error)")
            say("if that was ~5000 ms: too slow through the review screens. Reopen the Ethereum app on the Ledger, then retry")
            return nil
        }
    }

    // MARK: Sepolia sign + broadcast (buttons 5/6)

    private func signSepolia() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        signed = nil
        txHash = nil

        let toHex = Self.strip0x(recipient.trimmingCharacters(in: .whitespaces))
        guard toHex.count == 40, let to = Self.bytes(fromHex: toHex) else { say("bad recipient (want 0x + 40 hex chars)"); return }
        guard let value = Self.weiMinimal(amount) else { say("bad amount (want e.g. 0.001)"); return }

        // Use the account the Ledger actually holds, so nonce and balance can't belong to another seed.
        guard let addrResp = await transmitOne("E002000015058000002C8000003C800000000000000000000000"),
              let addr = Self.ethAddress(from: addrResp), addr.count == 40 else {
            say("couldn't read the address from the Ledger")
            return
        }
        let from = "0x" + addr.lowercased()
        say("device address: 0x\(addr)")

        do {
            let nonce = try await rpcQuantity("eth_getTransactionCount", [from, "pending"])
            var gasPrice = try await rpcQuantity("eth_gasPrice", [Any]())
            if gasPrice > 50_000_000_000 { say("gasPrice \(gasPrice) wei > 50 gwei, capping"); gasPrice = 50_000_000_000 }
            let balanceHex = try await rpcCall("eth_getBalance", [from, "latest"]) as? String ?? "0x0"
            say("Sepolia chainId \(Self.chainId) · nonce \(nonce) · gasPrice \(gasPrice) wei · balance \(Self.ethString(hexWei: balanceHex)) ETH")

            let unsigned = Self.legacyRLP(nonce: nonce, gasPrice: gasPrice, gasLimit: Self.gasLimit,
                                          to: to, value: value, chainId: Self.chainId)
            say("unsigned RLP (EIP-155 sighash fields): \(Self.hex(unsigned))")

            let data = Self.pathBytes + unsigned
            guard data.count <= 255 else { say("tx too big for one APDU (\(data.count)) — this build sends a single block"); return }
            let apdu = "E0040000" + String(format: "%02X", data.count) + Self.hex(data)

            guard let resp = await transmitOne(apdu) else { return }
            let b = [UInt8](resp)
            guard b.count == 67, b[65] == 0x90, b[66] == 0x00 else {
                say("unexpected sign response, \(b.count) bytes (want v|32|r|32|s|SW 9000)")
                return
            }
            // app-ethereum returns (chainId*2 + 35 + recidBits) truncated to one byte
            // (source: ui_common_sign_tx.c — "wrong for a large v, but ledgerjs will recover")
            let recid = ((Int(b[0]) - 35 - 2 * Int(Self.chainId)) % 256 + 256) % 256
            guard recid <= 1 else { say("bad v byte from device: \(b[0])"); return }
            let v = Self.chainId * 2 + 35 + UInt64(recid)
            let stx = SignedTx(from: from, nonce: nonce, gasPrice: gasPrice, gasLimit: Self.gasLimit, to: to, value: value,
                               v: v, r: Self.minimal(Array(b[1...32])), s: Self.minimal(Array(b[33...64])))
            signed = stx
            say("signature: v=\(v) r=\(Self.hex(Array(b[1...32]))) s=\(Self.hex(Array(b[33...64])))")
            say("raw signed tx: 0x\(stx.rawHex)")
            say("tap 6 to broadcast")
        } catch {
            say("network/RPC error: \(error.localizedDescription)")
        }
    }

    private func broadcast() async {
        guard !busy else { return }
        guard let stx = signed else { say("nothing signed yet — tap 5 first"); return }
        busy = true
        defer { busy = false }
        do {
            say("> eth_sendRawTransaction (0x\(stx.rawHex.prefix(32))…)")
            let h = try await rpcCall("eth_sendRawTransaction", ["0x" + stx.rawHex])
            guard let hs = h as? String, hs.hasPrefix("0x") else { say("unexpected RPC reply: \(h)"); return }
            txHash = hs
            signed = nil
            say("tx hash: \(hs)")
            // The node recovers the sender from the signature, so this catches a bad v/r/s.
            let tx = try await rpcCall("eth_getTransactionByHash", [hs]) as? [String: Any]
            if let sender = (tx?["from"] as? String)?.lowercased() {
                say(sender == stx.from ? "sender verified: \(sender)" : "WARNING: sender \(sender) is not the device address \(stx.from)")
            } else {
                say("sender not verified yet (node hasn't returned the tx)")
            }
        } catch {
            say("broadcast error: \(error.localizedDescription)")
        }
    }

    // MARK: JSON-RPC

    private struct RPCErr: LocalizedError {
        let msg: String
        var errorDescription: String? { msg }
    }

    private func rpcCall(_ method: String, _ params: [Any]) async throws -> Any {
        var req = URLRequest(url: Self.rpcURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 15
        req.httpBody = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": 1, "method": method, "params": params])
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw RPCErr(msg: "RPC HTTP status \((resp as? HTTPURLResponse)?.statusCode ?? -1)")
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw RPCErr(msg: "RPC: bad JSON")
        }
        if let e = obj["error"] { throw RPCErr(msg: "RPC: \(e)") }
        guard let result = obj["result"] else { throw RPCErr(msg: "RPC: no result") }
        return result
    }

    private func rpcQuantity(_ method: String, _ params: [Any]) async throws -> UInt64 {
        let r = try await rpcCall(method, params)
        guard let s = r as? String, s.hasPrefix("0x"), let v = UInt64(s.dropFirst(2), radix: 16) else {
            throw RPCErr(msg: "RPC: not a quantity: \(r)")
        }
        return v
    }

    // MARK: byte helpers

    /// Parses an ETH get-address response: pkLen | pubkey | addrLen | ascii addr | [chaincode] | SW
    static func ethAddress(from resp: Data) -> String? {
        let b = [UInt8](resp)
        guard b.count > 2, b[b.count - 2] == 0x90, b[b.count - 1] == 0x00, let pkLen = b.first else { return nil }
        let addrLenIdx = 1 + Int(pkLen)
        guard addrLenIdx < b.count else { return nil }
        let addrLen = Int(b[addrLenIdx])
        guard addrLenIdx + 1 + addrLen <= b.count - 2 else { return nil }
        return String(bytes: b[(addrLenIdx + 1)..<(addrLenIdx + 1 + addrLen)], encoding: .ascii)
    }

    static func legacyRLP(nonce: UInt64, gasPrice: UInt64, gasLimit: UInt64, to: [UInt8],
                          value: [UInt8], chainId: UInt64) -> [UInt8] {
        rlpList([minimal(nonce), minimal(gasPrice), minimal(gasLimit), to, value, [], minimal(chainId), [], []])
    }

    static func minimal(_ n: UInt64) -> [UInt8] { minimal(be(n)) }

    static func be(_ n: UInt64) -> [UInt8] {
        (0..<8).reversed().map { UInt8((n >> (8 * $0)) & 0xFF) }
    }

    /// Strips leading zero bytes (canonical RLP integer); zero encodes as the empty string (0x80).
    static func minimal(_ b: [UInt8]) -> [UInt8] {
        var i = 0
        while i < b.count - 1 && b[i] == 0 { i += 1 }
        let out = Array(b[i...])
        return out == [0x00] ? [] : out
    }

    static func rlpItem(_ b: [UInt8]) -> [UInt8] {
        if b.isEmpty { return [0x80] }
        if b.count == 1 && b[0] <= 0x7f { return b }
        return rlpHead(b.count, 0x80) + b
    }

    static func rlpList(_ items: [[UInt8]]) -> [UInt8] {
        let payload = items.flatMap(rlpItem)
        return rlpHead(payload.count, 0xC0) + payload
    }

    static func rlpHead(_ len: Int, _ base: UInt8) -> [UInt8] {
        if len <= 55 { return [base + UInt8(len)] }
        var l = len, beLen: [UInt8] = []
        while l > 0 { beLen.insert(UInt8(l & 0xFF), at: 0); l >>= 8 }
        return [base + 55 + UInt8(beLen.count)] + beLen
    }

    /// "0.1" -> minimal big-endian wei bytes (no BigInt needed; ≤ 32 bytes).
    static func weiMinimal(_ s: String) -> [UInt8]? {
        let t = s.trimmingCharacters(in: .whitespaces)
        let parts = t.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count <= 2 else { return nil }
        let ip = parts[0], fp = parts.count == 2 ? parts[1] : ""
        let isDigit: (Character) -> Bool = { $0.isASCII && $0.isNumber }
        guard !ip.isEmpty, ip.allSatisfy(isDigit), fp.allSatisfy(isDigit), fp.count <= 18 else { return nil }
        let digits = (ip == "0" ? "" : ip) + fp + String(repeating: "0", count: 18 - fp.count)
        var out: [UInt8] = []
        for ch in digits {
            guard let d = ch.wholeNumberValue else { return nil }
            var carry = UInt32(d)
            for i in stride(from: out.count - 1, through: 0, by: -1) {
                let v = UInt32(out[i]) * 10 + carry
                out[i] = UInt8(v & 0xFF)
                carry = v >> 8
            }
            while carry > 0 { out.insert(UInt8(carry & 0xFF), at: 0); carry >>= 8 }
        }
        guard out.count <= 32 else { return nil }
        return out == [0x00] ? [] : out
    }

    /// "0x..." wei -> exact decimal ETH string. Handles balances too large for UInt64 (over about 18.4 ETH).
    static func ethString(hexWei: String) -> String {
        var decimal = [0]  // little-endian decimal digits
        for ch in strip0x(hexWei) {
            guard let nibble = ch.hexDigitValue else { return "?" }
            var carry = nibble
            for i in decimal.indices {
                let v = decimal[i] * 16 + carry
                decimal[i] = v % 10
                carry = v / 10
            }
            while carry > 0 { decimal.append(carry % 10); carry /= 10 }
        }
        while decimal.count < 19 { decimal.append(0) }
        let digits = decimal.reversed().map(String.init).joined()
        let whole = digits.dropLast(18)
        var frac = String(digits.suffix(18))
        while frac.hasSuffix("0") { frac.removeLast() }
        return frac.isEmpty ? String(whole) : "\(whole).\(frac)"
    }

    static func hex(_ b: [UInt8]) -> String { b.map { String(format: "%02X", $0) }.joined() }

    static func bytes(fromHex s: String) -> [UInt8]? {
        // UInt8(_:radix:) alone would accept a sign, like "+f"
        guard s.allSatisfy({ $0.isASCII && $0.isHexDigit }) else { return nil }
        var t = s
        if t.count % 2 != 0 { t = "0" + t }
        var out: [UInt8] = []
        var i = t.startIndex
        while i < t.endIndex {
            let j = t.index(after: i)
            guard let v = UInt8(t[i...j], radix: 16) else { return nil }
            out.append(v)
            i = t.index(after: j)
        }
        return out
    }

    static func strip0x(_ s: String) -> String {
        (s.hasPrefix("0x") || s.hasPrefix("0X")) ? String(s.dropFirst(2)) : s
    }
}

extension Data {
    init(hex: String) {
        let chars = Array(hex)
        self.init(stride(from: 0, to: chars.count, by: 2).map { UInt8(String(chars[$0...$0 + 1]), radix: 16)! })
    }
    var hex: String { map { String(format: "%02X", $0) }.joined() }
}

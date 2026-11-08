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
            let items = [EthCodec.minimal(nonce), EthCodec.minimal(gasPrice), EthCodec.minimal(gasLimit),
                         to, value, [], EthCodec.minimal(v), r, s]
            return EthCodec.hex(EthCodec.rlpList(items))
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
                if apdu.hasPrefix("E002"), let addr = EthCodec.ethAddress(from: resp) { say("  address: 0x\(addr)") }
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

        let toHex = EthCodec.strip0x(recipient.trimmingCharacters(in: .whitespaces))
        guard toHex.count == 40, let to = EthCodec.bytes(fromHex: toHex) else { say("bad recipient (want 0x + 40 hex chars)"); return }
        guard let value = EthCodec.weiMinimal(amount) else { say("bad amount (want e.g. 0.001)"); return }

        // Use the account the Ledger actually holds, so nonce and balance can't belong to another seed.
        guard let addrResp = await transmitOne("E002000015058000002C8000003C800000000000000000000000"),
              let addr = EthCodec.ethAddress(from: addrResp), addr.count == 40 else {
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
            say("Sepolia chainId \(Self.chainId) · nonce \(nonce) · gasPrice \(gasPrice) wei · balance \(EthCodec.ethString(hexWei: balanceHex)) ETH")

            let unsigned = EthCodec.legacyRLP(nonce: nonce, gasPrice: gasPrice, gasLimit: Self.gasLimit,
                                          to: to, value: value, chainId: Self.chainId)
            say("unsigned RLP (EIP-155 sighash fields): \(EthCodec.hex(unsigned))")

            let data = Self.pathBytes + unsigned
            guard data.count <= 255 else { say("tx too big for one APDU (\(data.count)) — this build sends a single block"); return }
            let apdu = "E0040000" + String(format: "%02X", data.count) + EthCodec.hex(data)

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
                               v: v, r: EthCodec.minimal(Array(b[1...32])), s: EthCodec.minimal(Array(b[33...64])))
            signed = stx
            say("signature: v=\(v) r=\(EthCodec.hex(Array(b[1...32]))) s=\(EthCodec.hex(Array(b[33...64])))")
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
}

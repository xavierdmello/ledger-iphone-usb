// Byte, hex and RLP helpers shared by the probe screen and the dApp browser.

import Foundation

enum EthCodec {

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

    /// List from items that are already RLP-encoded (lets a list contain nested lists).
    static func rlpEncodedList(_ encodedItems: [[UInt8]]) -> [UInt8] {
        let payload = encodedItems.flatMap { $0 }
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

    /// "1.5" -> minimal big-endian base units for a token with `decimals` decimals.
    static func parseUnits(_ s: String, decimals: Int) -> [UInt8]? {
        let t = s.trimmingCharacters(in: .whitespaces)
        let parts = t.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard parts.count <= 2 else { return nil }
        let ip = parts[0], fp = parts.count == 2 ? parts[1] : ""
        let isDigit: (Character) -> Bool = { $0.isASCII && $0.isNumber }
        guard !ip.isEmpty, ip.allSatisfy(isDigit), fp.allSatisfy(isDigit), fp.count <= decimals else { return nil }
        let digits = ip + fp + String(repeating: "0", count: decimals - fp.count)
        var out: [UInt8] = []
        for ch in digits {
            var carry = UInt32(ch.wholeNumberValue ?? 0)
            for i in stride(from: out.count - 1, through: 0, by: -1) {
                let v = UInt32(out[i]) * 10 + carry
                out[i] = UInt8(v & 0xFF)
                carry = v >> 8
            }
            while carry > 0 { out.insert(UInt8(carry & 0xFF), at: 0); carry >>= 8 }
        }
        guard out.count <= 32 else { return nil }
        return minimal(out.isEmpty ? [0] : out)
    }

    /// "0x..." base units -> decimal string with `decimals` decimals, trimmed; `maxFraction` limits shown decimals.
    static func formatUnits(hex: String, decimals: Int, maxFraction: Int = 6) -> String {
        var decimal = [0]  // little-endian decimal digits
        for ch in strip0x(hex) {
            guard let nibble = ch.hexDigitValue else { return "?" }
            var carry = nibble
            for i in decimal.indices {
                let v = decimal[i] * 16 + carry
                decimal[i] = v % 10
                carry = v / 10
            }
            while carry > 0 { decimal.append(carry % 10); carry /= 10 }
        }
        while decimal.count < decimals + 1 { decimal.append(0) }
        let digits = decimal.reversed().map(String.init).joined()
        let whole = String(digits.dropLast(decimals)).drop { $0 == "0" }
        var frac = String(digits.suffix(decimals).prefix(maxFraction))
        while frac.hasSuffix("0") { frac.removeLast() }
        let w = whole.isEmpty ? "0" : String(whole)
        return frac.isEmpty ? w : "\(w).\(frac)"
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
    /// EIP-1559 transaction with an empty access list: 0x02 || rlp([chainId, nonce, tip, maxFee, gas, to, value, data, [], (yParity, r, s)?]).
    /// Numeric fields are minimal big-endian bytes; `to` is 20 bytes, or empty for contract creation.
    static func eip1559(chainId: UInt64, nonce: [UInt8], tip: [UInt8], maxFee: [UInt8], gas: [UInt8],
                        to: [UInt8], value: [UInt8], data: [UInt8],
                        signature: (yParity: UInt8, r: [UInt8], s: [UInt8])? = nil) -> [UInt8] {
        var items = [minimal(chainId), nonce, tip, maxFee, gas, to, value, data].map(rlpItem) + [[0xC0]]
        if let sig = signature {
            items += [rlpItem(minimal(UInt64(sig.yParity))), rlpItem(minimal(sig.r)), rlpItem(minimal(sig.s))]
        }
        return [0x02] + rlpEncodedList(items)
    }

    /// "0x..." quantity or data -> minimal big-endian bytes (empty for zero).
    static func quantityBytes(_ hex: String) -> [UInt8]? {
        let h = strip0x(hex)
        if h.isEmpty { return [] }
        guard let b = bytes(fromHex: h) else { return nil }
        return minimal(b)
    }

    /// "0x..." data -> bytes, keeping leading zeros.
    static func dataBytes(_ hex: String) -> [UInt8]? {
        let h = strip0x(hex)
        if h.isEmpty { return [] }
        guard h.count % 2 == 0 else { return nil }
        return bytes(fromHex: h)
    }

    static func hexQuantity(_ n: UInt64) -> String { "0x" + String(n, radix: 16) }

    static func uint64(_ hex: String) -> UInt64? { UInt64(strip0x(hex), radix: 16) }
}


extension Data {
    init(hex: String) {
        let chars = Array(hex)
        self.init(stride(from: 0, to: chars.count, by: 2).map { UInt8(String(chars[$0...$0 + 1]), radix: 16)! })
    }
    var hex: String { map { String(format: "%02X", $0) }.joined() }
}

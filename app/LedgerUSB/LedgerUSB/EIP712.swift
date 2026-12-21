// EIP-712 typed data (eth_signTypedData_v4) for the Ledger Ethereum app's "full" (V1) mode:
// the app gets the schema and every value, hashes on the device, and shows each field on its screen.
// Byte formats follow app-ethereum doc/apdu.md and its Python client (eip712/InputData.py).
// Without Ledger-signed display descriptors the Ledger treats this as blind signing, so the
// "Blind signing" setting of the Ethereum app must be on.

import Foundation

enum EIP712 {
    struct EncodeError: Error, LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    private enum FieldType: UInt8 {
        case custom = 0, int, uint, address, bool, string, fixedBytes, dynamicBytes
    }

    private struct Field {
        let name: String
        let baseType: String          // "uint", "address", or a struct name
        let kind: FieldType
        let size: Int?                // bytes, for intN/uintN/bytesN
        let arrayLevels: [Int?]       // outermost first; nil = dynamic
    }

    /// All APDUs to send in one session, ending with the sign command for `pathBytes`.
    static func apdus(typedData json: [String: Any], pathBytes: [UInt8]) throws -> [[UInt8]] {
        guard let types = json["types"] as? [String: Any],
              let primaryType = json["primaryType"] as? String,
              let domain = json["domain"] as? [String: Any],
              let message = json["message"] as? [String: Any] else {
            throw EncodeError(message: "Typed data needs types, primaryType, domain and message.")
        }

        // Parse every struct, keeping the declared field order.
        var structs: [String: [Field]] = [:]
        var order: [String] = []
        for (name, value) in types {
            guard let list = value as? [[String: Any]] else { throw EncodeError(message: "Bad type \(name).") }
            structs[name] = try list.map { f in
                guard let n = f["name"] as? String, let t = f["type"] as? String else {
                    throw EncodeError(message: "Bad field in \(name).")
                }
                return try parseField(name: n, type: t, structs: types)
            }
            order.append(name)
        }
        // Domain first, as the Ledger's own client does; the rest in a stable order.
        order.sort { a, b in a == "EIP712Domain" ? true : (b == "EIP712Domain" ? false : a < b) }
        guard structs["EIP712Domain"] != nil else { throw EncodeError(message: "Typed data has no EIP712Domain type.") }
        guard structs[primaryType] != nil else { throw EncodeError(message: "Unknown primaryType \(primaryType).") }

        var out: [[UInt8]] = []

        // 1. Schema: every struct name, then its fields.
        for name in order {
            out.append(apdu(ins: 0x1A, p1: 0x00, p2: 0x00, Array(name.utf8)))
            for f in structs[name]! { out.append(apdu(ins: 0x1A, p1: 0x00, p2: 0xFF, try fieldDefinition(f))) }
        }

        // 2. Values: the domain, then the message, depth first in schema order.
        out.append(apdu(ins: 0x1C, p1: 0x00, p2: 0x00, Array("EIP712Domain".utf8)))
        try appendStruct("EIP712Domain", value: domain, structs: structs, into: &out)
        out.append(apdu(ins: 0x1C, p1: 0x00, p2: 0x00, Array(primaryType.utf8)))
        try appendStruct(primaryType, value: message, structs: structs, into: &out)

        // 3. Sign (V1 "full" implementation): the device hashes and asks the user.
        out.append(apdu(ins: 0x0C, p1: 0x00, p2: 0x01, pathBytes))
        return out
    }

    /// Some libraries (viem) leave EIP712Domain out of `types`; rebuild it from the domain's keys,
    /// in the standard order, as they do when hashing.
    static func withDomainType(_ json: [String: Any]) -> [String: Any] {
        guard var types = json["types"] as? [String: Any], types["EIP712Domain"] == nil,
              let domain = json["domain"] as? [String: Any] else { return json }
        let standard: [(String, String)] = [("name", "string"), ("version", "string"), ("chainId", "uint256"),
                                            ("verifyingContract", "address"), ("salt", "bytes32")]
        types["EIP712Domain"] = standard.filter { domain[$0.0] != nil }.map { ["name": $0.0, "type": $0.1] }
        var out = json
        out["types"] = types
        return out
    }

    // MARK: schema

    private static func parseField(name: String, type: String, structs: [String: Any]) throws -> Field {
        // Peel array suffixes: "uint8[2][]" -> base "uint8", levels [2, nil] (outermost first).
        var base = type
        var levels: [Int?] = []
        while base.hasSuffix("]"), let open = base.lastIndex(of: "[") {
            let inner = base[base.index(after: open)..<base.index(before: base.endIndex)]
            levels.insert(inner.isEmpty ? nil : Int(inner), at: 0)
            base = String(base[..<open])
        }
        if structs[base] != nil {
            return Field(name: name, baseType: base, kind: .custom, size: nil, arrayLevels: levels)
        }
        let digits = base.drop { !$0.isNumber }
        let word = String(base.prefix(base.count - digits.count))
        let n = digits.isEmpty ? nil : Int(digits)
        switch word {
        case "uint", "int":
            let bits = n ?? 256
            guard bits >= 8, bits <= 256, bits % 8 == 0 else { throw EncodeError(message: "Bad integer type \(type).") }
            return Field(name: name, baseType: word, kind: word == "uint" ? .uint : .int, size: bits / 8, arrayLevels: levels)
        case "address": return Field(name: name, baseType: word, kind: .address, size: nil, arrayLevels: levels)
        case "bool": return Field(name: name, baseType: word, kind: .bool, size: nil, arrayLevels: levels)
        case "string": return Field(name: name, baseType: word, kind: .string, size: nil, arrayLevels: levels)
        case "bytes":
            if let n {
                guard (1...32).contains(n) else { throw EncodeError(message: "Bad bytes type \(type).") }
                return Field(name: name, baseType: word, kind: .fixedBytes, size: n, arrayLevels: levels)
            }
            return Field(name: name, baseType: word, kind: .dynamicBytes, size: nil, arrayLevels: levels)
        default:
            throw EncodeError(message: "Unknown type \(type).")
        }
    }

    private static func fieldDefinition(_ f: Field) throws -> [UInt8] {
        var desc = f.kind.rawValue
        if !f.arrayLevels.isEmpty { desc |= 0x80 }
        if f.size != nil { desc |= 0x40 }
        var d: [UInt8] = [desc]
        if f.kind == .custom { d += try shortString(f.baseType) }
        if let s = f.size { d.append(UInt8(s)) }
        if !f.arrayLevels.isEmpty {
            d.append(UInt8(f.arrayLevels.count))
            for level in f.arrayLevels {
                if let n = level { d += [1, UInt8(n)] } else { d.append(0) }
            }
        }
        d += try shortString(f.name)
        return d
    }

    private static func shortString(_ s: String) throws -> [UInt8] {
        let b = Array(s.utf8)
        guard b.count <= 255 else { throw EncodeError(message: "Name too long: \(s).") }
        return [UInt8(b.count)] + b
    }

    // MARK: values

    private static func appendStruct(_ name: String, value: Any, structs: [String: [Field]], into out: inout [[UInt8]]) throws {
        guard let fields = structs[name], let obj = value as? [String: Any] else {
            throw EncodeError(message: "Value of \(name) isn't an object.")
        }
        for f in fields {
            guard let v = obj[f.name] else { throw EncodeError(message: "\(name).\(f.name) is missing.") }
            try appendField(f, value: v, levelsLeft: f.arrayLevels.count, structs: structs, into: &out)
        }
    }

    private static func appendField(_ f: Field, value: Any, levelsLeft: Int, structs: [String: [Field]], into out: inout [[UInt8]]) throws {
        if levelsLeft > 0 {
            guard let items = value as? [Any] else { throw EncodeError(message: "\(f.name) should be an array.") }
            guard items.count <= 255 else { throw EncodeError(message: "\(f.name) has too many items for the Ledger.") }
            // Levels are listed outermost first; the one being walked is levels[count - levelsLeft].
            if let fixed = f.arrayLevels[f.arrayLevels.count - levelsLeft], fixed != items.count {
                throw EncodeError(message: "\(f.name) should have \(fixed) items.")
            }
            out.append(apdu(ins: 0x1C, p1: 0x00, p2: 0x0F, [UInt8(items.count)]))
            for item in items { try appendField(f, value: item, levelsLeft: levelsLeft - 1, structs: structs, into: &out) }
            return
        }
        if f.kind == .custom {
            try appendStruct(f.baseType, value: value, structs: structs, into: &out)
            return
        }
        // A field value: 2-byte big-endian length, then the raw value, in chunks of 255 (P1 01 = more to come).
        let raw = try encodeValue(f, value)
        var data = [UInt8(raw.count >> 8), UInt8(raw.count & 0xFF)] + raw
        while !data.isEmpty {
            let take = min(255, data.count)
            out.append(apdu(ins: 0x1C, p1: data.count > 255 ? 0x01 : 0x00, p2: 0xFF, Array(data[0..<take])))
            data.removeFirst(take)
        }
    }

    private static func encodeValue(_ f: Field, _ value: Any) throws -> [UInt8] {
        switch f.kind {
        case .uint, .int:
            return try integerBytes(value, size: f.size ?? 32, signed: f.kind == .int, field: f.name)
        case .bool:
            if let b = value as? Bool { return [b ? 1 : 0] }
            return try integerBytes(value, size: 1, signed: false, field: f.name)
        case .address:
            guard let s = value as? String, let b = hexBytes(s), b.count == 20 else {
                throw EncodeError(message: "\(f.name) isn't an address.")
            }
            return b
        case .string:
            guard let s = value as? String else { throw EncodeError(message: "\(f.name) isn't a string.") }
            return Array(s.utf8)
        case .fixedBytes:
            guard let s = value as? String, let b = hexBytes(s), b.count <= (f.size ?? 32) else {
                throw EncodeError(message: "\(f.name) isn't bytes\(f.size ?? 32).")
            }
            return b + [UInt8](repeating: 0, count: (f.size ?? 32) - b.count)  // left-aligned, as in the ABI
        case .dynamicBytes:
            guard let s = value as? String, let b = hexBytes(s) else { throw EncodeError(message: "\(f.name) isn't bytes.") }
            return b
        case .custom:
            throw EncodeError(message: "\(f.name) is a struct.")
        }
    }

    /// "0x…" with an odd digit count gets a leading zero, as eth_account does.
    private static func hexBytes(_ s: String) -> [UInt8]? {
        guard s.hasPrefix("0x") || s.hasPrefix("0X") else { return nil }
        var digits = String(s.dropFirst(2))
        if digits.count % 2 == 1 { digits = "0" + digits }
        var out: [UInt8] = []
        out.reserveCapacity(digits.count / 2)
        var i = digits.startIndex
        while i < digits.endIndex {
            let j = digits.index(i, offsetBy: 2)
            guard let byte = UInt8(digits[i..<j], radix: 16) else { return nil }
            out.append(byte)
            i = j
        }
        return out
    }

    /// Minimal big-endian bytes (0 is one zero byte); negatives in two's complement over `size` bytes.
    private static func integerBytes(_ value: Any, size: Int, signed: Bool, field: String) throws -> [UInt8] {
        var negative = false
        var magnitude: [UInt8]   // big-endian
        if let n = value as? NSNumber, !(value is String) {
            let d = n.doubleValue
            guard d == d.rounded(), abs(d) < 9.007e15 else { throw EncodeError(message: "\(field) isn't a safe integer.") }
            negative = d < 0
            magnitude = bigEndian(UInt64(abs(d)))
        } else if let s = (value as? String)?.trimmingCharacters(in: .whitespaces) {
            var t = Substring(s)
            if t.hasPrefix("-") { negative = true; t = t.dropFirst() }
            if t.hasPrefix("0x") || t.hasPrefix("0X") {
                guard let b = hexBytes("0x" + t.dropFirst(2)) else { throw EncodeError(message: "\(field) isn't a number.") }
                magnitude = b
            } else {
                guard let b = decimalBytes(String(t)) else { throw EncodeError(message: "\(field) isn't a number.") }
                magnitude = b
            }
        } else {
            throw EncodeError(message: "\(field) isn't a number.")
        }
        while magnitude.first == 0 { magnitude.removeFirst() }
        if magnitude.isEmpty { return [0] }
        guard magnitude.count <= size else { throw EncodeError(message: "\(field) is too large.") }
        if !negative {
            if signed, magnitude.count == size, magnitude[0] & 0x80 != 0 { throw EncodeError(message: "\(field) is too large.") }
            return magnitude
        }
        guard signed else { throw EncodeError(message: "\(field) can't be negative.") }
        // Two's complement over `size` bytes, then strip leading 0x00 bytes as the Ledger client does.
        var full = [UInt8](repeating: 0, count: size - magnitude.count) + magnitude
        for i in full.indices { full[i] = ~full[i] }
        var i = full.count - 1
        while true {
            let (sum, carry) = full[i].addingReportingOverflow(1)
            full[i] = sum
            if !carry || i == 0 { break }
            i -= 1
        }
        guard full[0] & 0x80 != 0 else { throw EncodeError(message: "\(field) is too small.") }
        return full
    }

    private static func bigEndian(_ v: UInt64) -> [UInt8] {
        (0..<8).map { UInt8((v >> (56 - 8 * UInt64($0))) & 0xFF) }
    }

    /// Decimal string to big-endian bytes, without a bignum library.
    private static func decimalBytes(_ s: String) -> [UInt8]? {
        guard !s.isEmpty, s.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
        var bytes: [UInt8] = [0]   // little-endian while building
        for ch in s.utf8 {
            var carry = UInt16(ch - 48)
            for i in bytes.indices {
                let x = UInt16(bytes[i]) * 10 + carry
                bytes[i] = UInt8(x & 0xFF)
                carry = x >> 8
            }
            while carry > 0 { bytes.append(UInt8(carry & 0xFF)); carry >>= 8 }
        }
        return bytes.reversed()
    }

    private static func apdu(ins: UInt8, p1: UInt8, p2: UInt8, _ data: [UInt8]) -> [UInt8] {
        [0xE0, ins, p1, p2, UInt8(data.count)] + data
    }
}

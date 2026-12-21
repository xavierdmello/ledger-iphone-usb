// Talks to the Ethereum app on a USB Ledger through CryptoTokenKit (CCID).
// One request at a time: the Ledger can only review one thing.

import CryptoTokenKit
import Foundation

enum LedgerError: LocalizedError {
    case noReader
    case noCard
    case sessionRefused
    case status(UInt16)
    case badResponse(String)

    var errorDescription: String? {
        switch self {
        case .noReader:
            return "No Ledger found. Plug it in, unlock it and open the Ethereum app."
        case .noCard:
            return "The Ledger isn't ready. Reopen the Ethereum app on it."
        case .sessionRefused:
            return "The Ledger refused the connection. Reopen the Ethereum app on it."
        case .status(let sw):
            switch sw {
            case 0x6985: return "Rejected on the Ledger."
            case 0x6A80: return "The Ledger refused this data. For contract calls and typed messages, turn on Blind signing in the Ethereum app's settings."
            case 0x6D00, 0x6E00: return "Open the Ethereum app on the Ledger."
            case 0x5515, 0x6982: return "Unlock the Ledger."
            default: return String(format: "Ledger returned status %04X.", sw)
            }
        case .badResponse(let what):
            return "Unexpected reply from the Ledger: \(what)"
        }
    }

    var userRejected: Bool {
        if case .status(0x6985) = self { return true }
        return false
    }

    /// Unplugged, locked, or the Ethereum app isn't open: worth waiting for the user rather than failing.
    var isNotReady: Bool {
        switch self {
        case .noReader, .noCard, .sessionRefused: return true
        case .status(let sw): return [0x5515, 0x6982, 0x6D00, 0x6E00, 0x6511, 0x6E01].contains(sw)
        case .badResponse: return false
        }
    }
}

struct LedgerSignature {
    let v: UInt8
    let r: [UInt8]
    let s: [UInt8]
}

actor LedgerDevice {
    static let shared = LedgerDevice()

    /// m/44'/60'/0'/0/0, as the Ethereum app expects it: count, then u32 big-endian indexes.
    static let pathBytes: [UInt8] = [0x05,
        0x80, 0x00, 0x00, 0x2C,
        0x80, 0x00, 0x00, 0x3C,
        0x80, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00,
        0x00, 0x00, 0x00, 0x00]

    /// Address at m/44'/60'/0'/0/0, as "0x" + 40 hex chars.
    func address(confirmOnDevice: Bool = false) async throws -> String {
        #if targetEnvironment(simulator)
        // The Simulator has no USB, so it can't reach a Ledger. Use the dev Ledger's known address so
        // connect flows can be debugged there; signing still fails and needs a real iPhone.
        return Self.simulatorAddress
        #endif
        let apdu: [UInt8] = [0xE0, 0x02, confirmOnDevice ? 0x01 : 0x00, 0x00, UInt8(Self.pathBytes.count)] + Self.pathBytes
        let resp = try await exchange([apdu])
        guard let addr = EthCodec.ethAddress(from: Data(resp + [0x90, 0x00])), addr.count == 40 else {
            throw LedgerError.badResponse("address")
        }
        return "0x" + addr
    }

    /// Signs a typed (EIP-2718) transaction payload, e.g. 0x02 || rlp(...). Returns v as y-parity (0 or 1).
    func signTypedTransaction(_ payload: [UInt8]) async throws -> LedgerSignature {
        let first = Self.pathBytes
        let apdus = Self.chunked(ins: 0x04, firstPrefix: first, body: payload)
        return try Self.signature(try await exchange(apdus))
    }

    /// personal_sign: the Ledger hashes "\u{19}Ethereum Signed Message:\n" + len + message. v is 27 or 28.
    func signPersonalMessage(_ message: [UInt8]) async throws -> LedgerSignature {
        let len = UInt32(message.count)
        let first = Self.pathBytes + [UInt8(len >> 24), UInt8((len >> 16) & 0xFF), UInt8((len >> 8) & 0xFF), UInt8(len & 0xFF)]
        let apdus = Self.chunked(ins: 0x08, firstPrefix: first, body: message)
        return try Self.signature(try await exchange(apdus))
    }

    /// eth_signTypedData_v4: sends the schema and values (see EIP712.swift), then the sign command,
    /// all in one session. v is 27 or 28.
    func signTypedData(_ typedData: [String: Any]) async throws -> LedgerSignature {
        let apdus = try EIP712.apdus(typedData: typedData, pathBytes: Self.pathBytes)
        return try Self.signature(try await exchange(apdus))
    }

    #if targetEnvironment(simulator)
    static let simulatorAddress = "0xc45c38f6185080E1DCcf3B75bcd015dB93CF0E3D"
    #endif

    // MARK: transport

    /// Splits into APDUs of at most 255 data bytes. P1 = 00 for the first block, 80 for the rest.
    static func chunked(ins: UInt8, firstPrefix: [UInt8], body: [UInt8]) -> [[UInt8]] {
        var out: [[UInt8]] = []
        var offset = 0
        var first = true
        repeat {
            let room = 255 - (first ? firstPrefix.count : 0)
            let take = min(room, body.count - offset)
            let data = (first ? firstPrefix : []) + Array(body[offset..<(offset + take)])
            out.append([0xE0, ins, first ? 0x00 : 0x80, 0x00, UInt8(data.count)] + data)
            offset += take
            first = false
        } while offset < body.count
        return out
    }

    private static func signature(_ resp: [UInt8]) throws -> LedgerSignature {
        guard resp.count == 65 else { throw LedgerError.badResponse("signature of \(resp.count) bytes") }
        return LedgerSignature(v: resp[0], r: Array(resp[1...32]), s: Array(resp[33...64]))
    }

    /// Sends APDUs in one session. Every APDU must answer 9000; returns the last reply without its status word.
    private func exchange(_ apdus: [[UInt8]]) async throws -> [UInt8] {
        guard let mgr = TKSmartCardSlotManager.default, let name = mgr.slotNames.first,
              let slot = mgr.slotNamed(name) else { throw LedgerError.noReader }
        guard let card = slot.makeSmartCard() else { throw LedgerError.noCard }
        guard try await card.beginSession() else { throw LedgerError.sessionRefused }
        defer { card.endSession() }
        var last: [UInt8] = []
        for apdu in apdus {
            let resp = [UInt8](try await card.transmit(Data(apdu)))
            guard resp.count >= 2 else { throw LedgerError.badResponse("short reply") }
            let sw = UInt16(resp[resp.count - 2]) << 8 | UInt16(resp[resp.count - 1])
            guard sw == 0x9000 else { throw LedgerError.status(sw) }
            last = Array(resp.dropLast(2))
        }
        return last
    }
}

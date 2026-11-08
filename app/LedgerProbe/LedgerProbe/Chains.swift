// EVM networks the browser knows about, and a small JSON-RPC client.
// Any network works: sites can add more with wallet_addEthereumChain after the user confirms (docs/DECISIONS.md D23).

import Foundation

struct Chain: Identifiable, Hashable {
    let id: UInt64
    let name: String
    let rpc: URL
    let explorer: String?

    var hexId: String { EthCodec.hexQuantity(id) }

    static let sepolia = Chain(id: 11_155_111, name: "Sepolia",
                               rpc: URL(string: "https://ethereum-sepolia-rpc.publicnode.com")!,
                               explorer: "https://sepolia.etherscan.io")

    static let builtIn: [Chain] = [
        Chain(id: 1, name: "Ethereum", rpc: URL(string: "https://ethereum-rpc.publicnode.com")!,
              explorer: "https://etherscan.io"),
        Chain(id: 8_453, name: "Base", rpc: URL(string: "https://base-rpc.publicnode.com")!,
              explorer: "https://basescan.org"),
        Chain(id: 10, name: "Optimism", rpc: URL(string: "https://optimism-rpc.publicnode.com")!,
              explorer: "https://optimistic.etherscan.io"),
        Chain(id: 42_161, name: "Arbitrum One", rpc: URL(string: "https://arbitrum-one-rpc.publicnode.com")!,
              explorer: "https://arbiscan.io"),
        Chain(id: 137, name: "Polygon", rpc: URL(string: "https://polygon-bor-rpc.publicnode.com")!,
              explorer: "https://polygonscan.com"),
        sepolia,
        Chain(id: 84_532, name: "Base Sepolia", rpc: URL(string: "https://base-sepolia-rpc.publicnode.com")!,
              explorer: "https://sepolia.basescan.org"),
        Chain(id: 17_000, name: "Holesky", rpc: URL(string: "https://ethereum-holesky-rpc.publicnode.com")!,
              explorer: "https://holesky.etherscan.io"),
    ]
}

struct ProviderError: Error {
    let code: Int
    let message: String

    static func rejected(_ m: String = "User rejected the request.") -> ProviderError { .init(code: 4001, message: m) }
    static let unauthorized = ProviderError(code: 4100, message: "Connect first with eth_requestAccounts.")
    static func unsupported(_ method: String) -> ProviderError { .init(code: 4200, message: "\(method) isn't supported.") }
    static func unknownChain(_ id: String) -> ProviderError {
        .init(code: 4902, message: "Unrecognized chain \(id). Add it with wallet_addEthereumChain.")
    }
    static func invalidParams(_ m: String) -> ProviderError { .init(code: -32602, message: m) }
    static func internalError(_ m: String) -> ProviderError { .init(code: -32603, message: m) }
}

enum RPC {
    static func call(_ chain: Chain, _ method: String, _ params: [Any]) async throws -> Any {
        var req = URLRequest(url: chain.rpc)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 20
        req.httpBody = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": 1, "method": method, "params": params])
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200,
              let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ProviderError.internalError("RPC request to \(chain.name) failed")
        }
        if let e = obj["error"] as? [String: Any] {
            throw ProviderError(code: e["code"] as? Int ?? -32603, message: e["message"] as? String ?? "RPC error")
        }
        return obj["result"] ?? NSNull()
    }

    static func quantity(_ chain: Chain, _ method: String, _ params: [Any]) async throws -> UInt64 {
        guard let s = try await call(chain, method, params) as? String, let v = EthCodec.uint64(s) else {
            throw ProviderError.internalError("\(method) didn't return a number")
        }
        return v
    }
}

// EVM networks the browser knows about, and a small JSON-RPC client.
// Any network works: sites can add more with wallet_addEthereumChain after the user confirms (docs/DECISIONS.md D23).

import Foundation

struct Chain: Identifiable, Hashable, Codable {
    let id: UInt64
    let name: String
    let rpc: URL
    let explorer: String?
    var symbol: String = "ETH"

    var hexId: String { EthCodec.hexQuantity(id) }

    private static func make(_ id: UInt64, _ name: String, _ symbol: String, _ rpc: String, _ explorer: String?) -> Chain {
        Chain(id: id, name: name, rpc: URL(string: rpc)!, explorer: explorer, symbol: symbol)
    }

    static let sepolia = make(11_155_111, "Sepolia", "ETH", "https://ethereum-sepolia-rpc.publicnode.com", "https://sepolia.etherscan.io")

    /// IDs, symbols, public RPCs and explorers from the chainid.network registry (checked 2026-11-08).
    static let builtIn: [Chain] = [
        make(1, "Ethereum", "ETH", "https://ethereum-rpc.publicnode.com", "https://etherscan.io"),
        make(8_453, "Base", "ETH", "https://base-rpc.publicnode.com", "https://basescan.org"),
        make(42_161, "Arbitrum One", "ETH", "https://arbitrum-one-rpc.publicnode.com", "https://arbiscan.io"),
        make(10, "Optimism", "ETH", "https://optimism-rpc.publicnode.com", "https://optimistic.etherscan.io"),
        make(143, "Monad", "MON", "https://rpc.monad.xyz", "https://monadvision.com"),
        make(4_326, "MegaETH", "ETH", "https://mainnet.megaeth.com/rpc", "https://mega.etherscan.io"),
        make(130, "Unichain", "ETH", "https://unichain-rpc.publicnode.com", "https://uniscan.xyz"),
        make(4_663, "Robinhood Chain", "ETH", "https://rpc.mainnet.chain.robinhood.com", "https://robinhoodchain.blockscout.com"),
        make(137, "Polygon", "POL", "https://polygon-bor-rpc.publicnode.com", "https://polygonscan.com"),
        make(56, "BNB Chain", "BNB", "https://bsc-rpc.publicnode.com", "https://bscscan.com"),
        make(43_114, "Avalanche", "AVAX", "https://avalanche-c-chain-rpc.publicnode.com", "https://snowscan.xyz"),
        make(59_144, "Linea", "ETH", "https://linea-rpc.publicnode.com", "https://lineascan.build"),
        make(534_352, "Scroll", "ETH", "https://scroll-rpc.publicnode.com", "https://scrollscan.com"),
        make(324, "zkSync Era", "ETH", "https://mainnet.era.zksync.io", "https://explorer.zksync.io"),
        make(81_457, "Blast", "ETH", "https://blast-rpc.publicnode.com", "https://blastscan.io"),
        make(80_094, "Berachain", "BERA", "https://berachain-rpc.publicnode.com", "https://berascan.com"),
        make(146, "Sonic", "S", "https://sonic-rpc.publicnode.com", "https://sonicscan.org"),
        make(57_073, "Ink", "ETH", "https://rpc-gel.inkonchain.com", "https://explorer.inkonchain.com"),
        make(2_741, "Abstract", "ETH", "https://api.mainnet.abs.xyz", "https://abscan.org"),
        make(1_868, "Soneium", "ETH", "https://rpc.soneium.org", "https://soneium.blockscout.com"),
        make(5_000, "Mantle", "MNT", "https://mantle-rpc.publicnode.com", "https://mantlescan.xyz"),
        make(7_777_777, "Zora", "ETH", "https://rpc.zora.energy", "https://explorer.zora.energy"),
        make(42_220, "Celo", "CELO", "https://forno.celo.org", "https://celoscan.io"),
        make(100, "Gnosis", "XDAI", "https://gnosis-rpc.publicnode.com", "https://gnosisscan.io"),
        sepolia,
        make(84_532, "Base Sepolia", "ETH", "https://base-sepolia-rpc.publicnode.com", "https://sepolia.basescan.org"),
        make(10_143, "Monad Testnet", "MON", "https://testnet-rpc.monad.xyz", "https://testnet.monadexplorer.com"),
        make(6_343, "MegaETH Testnet", "ETH", "https://carrot.megaeth.com/rpc", "https://testnet-mega.etherscan.io"),
        make(560_048, "Hoodi", "ETH", "https://rpc.hoodi.ethpandaops.io", "https://light-hoodi.beaconcha.in"),
        make(17_000, "Holesky", "ETH", "https://ethereum-holesky-rpc.publicnode.com", "https://holesky.etherscan.io"),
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

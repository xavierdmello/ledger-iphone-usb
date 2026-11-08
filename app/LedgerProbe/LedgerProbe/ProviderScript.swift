// The EIP-1193 provider injected into every page, announced through EIP-6963.
// Requests go to the native WalletModel through a WKScriptMessageHandlerWithReply named "ledgerUsb".

enum ProviderScript {
    static let handlerName = "ledgerUsb"

    static let source = #"""
(() => {
  if (window.__ledgerUsbProvider) return;
  const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.ledgerUsb;
  if (!handler) return;

  const listeners = {};
  const state = { chainId: null, accounts: [] };

  function emit(event, value) {
    if (event === "chainChanged") state.chainId = value;
    if (event === "accountsChanged") state.accounts = value;
    (listeners[event] || []).slice().forEach((fn) => { try { fn(value); } catch (e) { console.error(e); } });
  }

  async function request(args) {
    if (!args || typeof args.method !== "string") {
      throw Object.assign(new Error("Invalid request"), { code: -32600 });
    }
    const reply = await handler.postMessage({ method: args.method, params: Array.isArray(args.params) ? args.params : (args.params ? [args.params] : []) });
    if (reply && reply.error) {
      throw Object.assign(new Error(reply.error.message), { code: reply.error.code });
    }
    const result = reply ? reply.result : null;
    if (args.method === "eth_chainId") state.chainId = result;
    if (args.method === "eth_requestAccounts" || args.method === "eth_accounts") state.accounts = result;
    return result;
  }

  // MetaMask compatibility mode (opt-in, set natively before this script): sites that only accept MetaMask
  // look for isMetaMask and an EIP-6963 rdns starting with "io.metamask".
  const compat = window.__ledgerUsbCompat === true;
  const provider = {
    isLedgerUsb: true,
    isMetaMask: compat,
    _metamask: compat ? { isUnlocked: async () => true } : undefined,
    get _state() { return { accounts: state.accounts, isConnected: true, isUnlocked: true, initialized: true }; },
    request,
    on(event, fn) { (listeners[event] = listeners[event] || []).push(fn); return provider; },
    addListener(event, fn) { return provider.on(event, fn); },
    once(event, fn) { const w = (v) => { provider.removeListener(event, w); fn(v); }; return provider.on(event, w); },
    removeListener(event, fn) { listeners[event] = (listeners[event] || []).filter((f) => f !== fn); return provider; },
    off(event, fn) { return provider.removeListener(event, fn); },
    removeAllListeners(event) { if (event) delete listeners[event]; else Object.keys(listeners).forEach((k) => delete listeners[k]); return provider; },
    enable() { return request({ method: "eth_requestAccounts" }); },
    // Legacy callback APIs some older dApps still use.
    send(methodOrPayload, paramsOrCallback) {
      if (typeof methodOrPayload === "string") return request({ method: methodOrPayload, params: paramsOrCallback });
      return provider.sendAsync(methodOrPayload, paramsOrCallback);
    },
    sendAsync(payload, callback) {
      request(payload).then(
        (result) => callback(null, { id: payload.id, jsonrpc: "2.0", result }),
        (error) => callback(error, { id: payload.id, jsonrpc: "2.0", error: { code: error.code, message: error.message } })
      );
    },
    isConnected() { return true; },
    get chainId() { return state.chainId; },
    get selectedAddress() { return state.accounts[0] || null; },
  };

  window.__ledgerUsbProvider = provider;
  window.__ledgerUsbEmit = emit;
  if (!window.ethereum) {
    try { Object.defineProperty(window, "ethereum", { value: provider, configurable: true }); } catch (e) { window.ethereum = provider; }
  }

  const info = Object.freeze({
    uuid: "6b6f6c2e-6c65-6467-6572-2d7573622d31",
    name: compat ? "MetaMask (Ledger USB)" : "Ledger USB",
    rdns: compat ? "io.metamask" : "io.github.xavierdmello.ledgerusb",
    icon: "data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCA2NCA2NCI+PHJlY3Qgd2lkdGg9IjY0IiBoZWlnaHQ9IjY0IiByeD0iMTQiIGZpbGw9IiMxMTEiLz48cmVjdCB4PSIxNiIgeT0iMTgiIHdpZHRoPSIzMiIgaGVpZ2h0PSIyOCIgcng9IjQiIGZpbGw9Im5vbmUiIHN0cm9rZT0iI2ZmZiIgc3Ryb2tlLXdpZHRoPSI0Ii8+PHBhdGggZD0iTTI4IDQ2djhoOHYtOCIgZmlsbD0iI2ZmZiIvPjwvc3ZnPg==",
  });
  const announce = () => window.dispatchEvent(new CustomEvent("eip6963:announceProvider", { detail: Object.freeze({ info, provider }) }));
  window.addEventListener("eip6963:requestProvider", announce);
  announce();
  window.dispatchEvent(new Event("ethereum#initialized"));

  request({ method: "eth_chainId" }).then((id) => { state.chainId = id; emit("connect", { chainId: id }); }).catch(() => {});

  // MetaMask compatibility: MetaMask's own SDK (e.g. app.metamask.io) skips window.ethereum in "MetaMask's in-app
  // browser" and speaks MetaMask's Multichain API over window.postMessage instead (target "metamask-contentscript",
  // stream "metamask-multichain-provider"). Answer it here, translating to the provider above.
  if (compat) {
    const STREAM = "metamask-multichain-provider";
    const EVM_METHODS = ["eth_sendTransaction", "personal_sign", "eth_accounts", "eth_requestAccounts", "eth_chainId",
      "eth_blockNumber", "eth_call", "eth_estimateGas", "eth_gasPrice", "eth_getBalance", "eth_getBlockByNumber",
      "eth_getBlockByHash", "eth_getCode", "eth_getLogs", "eth_getTransactionByHash", "eth_getTransactionCount",
      "eth_getTransactionReceipt", "eth_feeHistory", "eth_maxPriorityFeePerGas", "wallet_switchEthereumChain",
      "wallet_addEthereumChain", "wallet_getPermissions", "wallet_requestPermissions", "web3_clientVersion"];
    let session = null; // { address, chains: Set of decimal chain ids }

    const scopes = () => {
      if (!session) return {};
      const out = {};
      for (const id of session.chains) {
        out["eip155:" + id] = { methods: EVM_METHODS, notifications: ["eth_subscription"], accounts: ["eip155:" + id + ":" + session.address] };
      }
      return out;
    };
    const log = (m) => { try { window.webkit.messageHandlers.ledgerUsbLog.postMessage("mm " + m); } catch (e) {} };
    const reply = (id, payload) => window.postMessage({ target: "metamask-inpage", data: { name: STREAM, data: Object.assign({ jsonrpc: "2.0", id }, payload) } }, location.origin);
    const notify = (method, params) => window.postMessage({ target: "metamask-inpage", data: { name: STREAM, data: { jsonrpc: "2.0", method, params } } }, location.origin);
    const chainsFrom = (params) => {
      const ids = new Set();
      const add = (obj) => Object.keys(obj || {}).forEach((k) => { const m = /^eip155:(\d+)$/.exec(k); if (m) ids.add(m[1]); });
      add(params && params.requiredScopes); add(params && params.optionalScopes);
      return ids;
    };

    async function handle(msg) {
      switch (msg.method) {
        case "wallet_getSession":
          return { sessionScopes: scopes() };
        case "wallet_createSession": {
          const accounts = await request({ method: "eth_requestAccounts" });
          const chains = chainsFrom(msg.params);
          if (chains.size === 0) chains.add(String(parseInt(state.chainId || (await request({ method: "eth_chainId" })), 16)));
          session = { address: accounts[0], chains };
          // MetaMask announces the new session; the SDK waits for this before it reports "connected".
          setTimeout(() => notify("wallet_sessionChanged", { sessionScopes: scopes() }), 0);
          return { sessionScopes: scopes(), sessionProperties: {} };
        }
        case "wallet_revokeSession":
          session = null;
          setTimeout(() => notify("wallet_sessionChanged", { sessionScopes: {} }), 0);
          return true;
        case "wallet_invokeMethod": {
          const scope = msg.params && msg.params.scope;
          const req = (msg.params && msg.params.request) || {};
          const m = /^eip155:(\d+)$/.exec(scope || "");
          if (!m) throw Object.assign(new Error("Unsupported scope " + scope), { code: 5100 });
          const want = "0x" + Number(m[1]).toString(16);
          const current = state.chainId || (await request({ method: "eth_chainId" }));
          if (want.toLowerCase() !== String(current).toLowerCase() && req.method !== "eth_chainId") {
            await request({ method: "wallet_switchEthereumChain", params: [{ chainId: want }] });
          }
          if (req.method === "eth_chainId") return want;
          return await request({ method: req.method, params: req.params || [] });
        }
        default:
          throw Object.assign(new Error(msg.method + " isn't supported"), { code: 4200 });
      }
    }

    // The SDK also sends some plain EIP-1193 requests (e.g. wallet_switchEthereumChain) over the "metamask-provider" stream.
    const LEGACY = "metamask-provider";
    window.addEventListener("message", (event) => {
      const d = event.data;
      if (event.origin !== location.origin || !d || d.target !== "metamask-contentscript" || !d.data || d.data.name !== LEGACY) return;
      const msg = d.data.data || {};
      log("legacy <- " + JSON.stringify(msg).slice(0, 300));
      if (msg.id === undefined || msg.id === null || !msg.method) return;
      const answer = (payload) => window.postMessage({ target: "metamask-inpage", data: { name: LEGACY, data: Object.assign({ jsonrpc: "2.0", id: msg.id }, payload) } }, location.origin);
      request({ method: msg.method, params: msg.params || [] }).then(
        (result) => answer({ result }),
        (e) => answer({ error: { code: e && e.code ? e.code : -32603, message: (e && e.message) || "Request failed" } })
      );
    });

    window.addEventListener("message", (event) => {
      const d = event.data;
      if (event.origin !== location.origin || !d || d.target !== "metamask-contentscript" || !d.data || d.data.name !== STREAM) return;
      const msg = d.data.data || {};
      log("<- " + JSON.stringify(msg).slice(0, 300));
      if (msg.id === undefined || msg.id === null) return;
      handle(msg).then(
        (result) => { log("-> " + msg.method + " ok " + JSON.stringify(result).slice(0, 300)); reply(msg.id, { result }); },
        (e) => { log("-> " + msg.method + " error " + (e && e.message)); reply(msg.id, { error: { code: e && e.code ? e.code : -32603, message: (e && e.message) || "Request failed" } }); }
      );
    });

    provider.on("accountsChanged", (accs) => {
      if (!session) return;
      if (!accs || accs.length === 0) session = null; else session.address = accs[0];
      notify("wallet_sessionChanged", { sessionScopes: scopes() });
    });
  }
})();
"""#
}

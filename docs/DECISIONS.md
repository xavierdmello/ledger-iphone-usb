# Decision & Q&A log

Questions the user asked and the answers/decisions reached, with reasoning. When a question comes up again, start here. Add new entries at the bottom (newest last), with a date.

---

### D1 — Goal and scope (2026-11-04)
**Goal:** connect a USB-only Ledger to an iPhone. "0 to 1 side project, hacky if needed"; jailbreak or not, everything allowed; shippability later.
**0→1 definition (agreed):** an app on the iPhone fetches an ETH address from the Ledger **over a USB cable**, confirmed on the Ledger screen, matching the address the Mac shows. "Your own app" is fine for the POC; Ledger Live / MetaMask would be a bonus.

### D2 — The user's device is a **Nano S Plus** (not the original Nano S)
Consequences (all positive):
- Current SDK: CCID is one Makefile line (`ENABLE_USB_CCID = 1`); legacy Nano S needed `HAVE_USB_CLASS_CCID` + endpoint flags.
- USB-C → direct USB-C↔USB-C cable to iPhone 15+.
- Ledger's official **OpenPGP** app supports `nanos+` and is already CCID → zero-build smoke test.
- Still supported by Ledger (apps updated), sideloading allowed, more memory. Nano S frozen-app / EOL gotchas don't apply.
- Still no Bluetooth → BLE ideas unchanged; a BLE emulator must still pose as Nano X (no S Plus BLE identity exists).

### D3 — Primary route: CCID (smart card) + CryptoTokenKit + own iOS app
**Why:** it's the only USB channel iOS officially opens to apps whose abstraction *is* APDU-in/APDU-out — exactly the Ledger's native protocol (minimal impedance mismatch). No extra hardware, no jailbreak, no MFi. The Ledger SDK already ships the CCID class; we just turn it on. Searches found no one who has tried it (open territory, also unvalidated).

### D4 — Ledger Live / MetaMask: deferred, and why they're not "super hard" but a different problem
- As shipped, both speak **only BLE on iOS**. No USB work changes that.
- To use them over USB: fork and add a CCID transport. Transport is small (~150 lines); real cost is building/signing big React Native repos. Medium, mostly build-system pain. Do it after the probe works.
- Without forking: BLE fake-Nano-X bridge (arguably the easiest end-to-end demo of anything — an evening with a laptop — but not USB-to-phone), or IPA injection (IDEAS D4).

### D5 — "Do we need to run an app on the Ledger? Why can't we use the ETH app?"
- An app is **always** open when using a Ledger (also on Mac). Whatever app is open defines the USB interfaces (the USB stack lives in the app).
- **We do use the ETH app's code** — just not Ledger's signed build, because it lacks CCID. Official ETH app exposes HID + WebUSB + U2F:
  - HID, WebUSB → no iOS API.
  - U2F → only via the system WebAuthn ceremony; the old scramble-key APDU tunnel is gone from the current SDK, so the ETH app rejects those messages.
  - CCID → usable by iOS apps, but not in the official build.
- The OpenPGP app in Phase 1 is only a test fixture to check "does iOS see a Ledger reader"; it can't sign ETH.
- Ways around: (1) rebuild ETH with one line (`ENABLE_USB_CCID = 1`) — keeps HID for Mac; (2) keep official app + translator dongle; (3) jailbreak/TrollStore raw USB.

### D6 — "Wouldn't a different app give a different ETH account?" → **No** (user pressed "100%?" — yes)
- Keys come from the device-wide BIP39 seed → BIP32 master ("god key") → BIP44 path. The seed/master live in the Ledger OS; apps ask the OS to derive (curve, path). The derivation has **no app-identity input**. The OS only enforces per-app path allowlists (ETH app: `44'/60'`, `45'`, `12381/3600`) — out-of-policy = error, never a different key.
- Proof of independence: restoring the same 24 words on any device/wallet reproduces the same addresses.
- What *does* change accounts: BIP39 passphrase (new seed), different path (Ledger Live `m/44'/60'/x'/0/0` vs MetaMask `m/44'/60'/0'/0/x`; both agree on `m/44'/60'/0'/0/0`), different curve/address code.
- Don't trust, verify: compare `m/44'/60'/0'/0/0` from official app (Mac) vs rebuilt app (iPhone) — this is the Phase 2 success test.
- Flip side: because it IS the same account, a malicious build could leak keys for its allowed paths → build from Ledger's public source with only the one-line diff, in Ledger's Docker image; first tests behind a throwaway BIP39 passphrase.

### D7 — UX trade-off: "two extra apps?" → pushback in both directions
- Ledger side is a **swap**, not an extra app (rebuilt ETH still works with Ledger Live on Mac). Real costs: "not genuine" warning, PIN per install, Ledger Live may "update" it back, trust in a non-Ledger build — and it's **one rebuild per chain** (bigger than the user listed).
- iPhone side: some app is always needed (Ledger Live/MetaMask are apps); question is only whether it's *extra* — depends on where the CCID transport lives.
- Recommendation: POC stays rebuilt-ETH + own app. Product = two tracks: (1) software — upstream `ENABLE_USB_CCID = 1` to Ledger's official apps + CCID transport in Ledger Live iOS (zero extra apps, zero gadget, needs Ledger's yes); (2) hardware — BLE fake-Nano-X dongle (needs nobody's permission, zero extra apps). See IDEAS end-state table. A working probe = evidence for the upstream PR.

### D8 — Do jailbreak/TrollStore/hardware methods beat the CCID plan?
Not for the stated 0→1. Specific axes where others win:
- Jailbreak/TrollStore: stock Ledger apps, all chains, no driver uncertainty — but only on old-iOS phones, never shippable. Side track only if an old iPhone is available.
- CCID translator dongle: stock Ledger apps + we control what iOS sees; same iOS code → FALLBACK #1.
- BLE dongle: zero extra apps → product alternative; not USB.
- MIDI dongle: most iOS-certain dongle → FALLBACK #2.
Order: run 30-min CCID test first (cheapest, answers riskiest question) → rebuild ETH → if iOS rejects the Ledger reader, translator dongle.

### D9 — What is TrollStore
Permanent IPA installer (opa334) abusing CoreTrust bugs (CVE-2022-26766, CVE-2023-41991) so fake-signed apps are trusted as system-signed: permanent installs + **arbitrary (incl. private) entitlements**. Not a jailbreak. Only iOS 14.0b2–16.6.1, 16.7 RC, 17.0; fixed 17.0.1; can't downgrade. Useful for: our app gets raw USB entitlements → talks to official Ledger apps like a Mac does. Dedicated old phone only.

### D10 — "Isn't sideloading a thing now?" → yes, but it's distribution, not permissions
Xcode/free or paid Apple ID, AltStore/SideStore, EU marketplaces + web distribution, enterprise-cert services. All sign with an Apple-issued profile, and iOS checks entitlements against it — private entitlements (raw USB user clients) can't be in any developer profile. Sideloaded "crazy stuff" (emulators, JIT, tweaked IPAs) still runs in the sandbox. Sideloading helps us with: installing the probe app; later distribution; IPA injection into official Ledger Live/MetaMask (IDEAS D4).

### D11 — Work location and repo
- Repo: `xavierdmello/ledger-ios-usb` (private, created 2026-11-04). The cloud session that did the research was started in an unrelated repo (`xavierdmello/flappy-theo`) which was never modified; it couldn't be detached mid-session.
- **Move hands-on work to a local Claude Code session on the user's Mac.** The cloud container is Linux: no Xcode, can't build/sign/install iOS apps, can't see the iPhone or Ledger. Locally Claude can `xcodebuild`, install via `xcrun devicectl`, read logs, run the Mac CCID check, build the Ledger app in Docker, sideload, and read addresses.
- **Tip:** the iPhone has one port (occupied by the Ledger during tests) → pair iPhone with Xcode over Wi-Fi once ("Connect via network") so install/debug works wirelessly.
- All research was written into `docs/` before switching so nothing is lost (user requirement: past research dictates future work).
- The Xcode project is to be created by the local session (it can compile/verify immediately); `snippets/` has untested reference code.

### D12 — Safety invariants (apply to all work)
- Seed, PIN, secure screen + buttons are untouched; every signature still needs on-device confirmation. Always read what the Ledger screen shows.
- Ledger OS never modified; **never install a custom CA** (breaks Genuine Check).
- Reversible: delete sideloaded app, reinstall official from Ledger Live.
- Sideloaded builds: public source + minimal diff + Ledger's Docker builder; test behind a throwaway passphrase first.
- Never paste seeds/PINs/passphrases into chats, logs, issues or commits.

### D13 — "Can't a stock Nano S Plus already act like a YubiKey? Is this the same thing?" (2026-11-04) → Different
- The YubiKey-style feature is Ledger's official **Security Key** app (FIDO2/U2F). It proves identity to websites through the system WebAuthn flow. It uses separate P-256 keys, and it can't sign Ethereum transactions from the user's ETH account (RESEARCH §3.6).
- This project needs a raw APDU pipe to the **Ethereum** app. CCID provides that; WebAuthn doesn't.
- "Smart card" describes the USB wrapper only. The Ledger doesn't run card logic for ETH: `XfrBlock` payloads go straight to the app, and keys stay in the secure element (RESEARCH §3.7).
- Still worth doing: installing Security Key and trying `webauthn.io` in iPhone Safari is a cheap, official-apps-only check that the phone powers and accepts the Ledger over USB. It doesn't test CCID.
- Skepticism that stands: this route is unproven, and the SDK has no CCID time extensions, so button-press waits (and so signing) may time out (A4).

### D14 — After reviewing `app-openpgp` (2026-11-04)
- **Correction to D5/D7 and the README:** the ETH change isn't one line. WebUSB shares CCID's endpoints and must be disabled, and `DISABLE_OS_IO_STACK_USE = 1` is likely needed too (RESEARCH §3.8).
- **Phase 1 also tests the button wait** with `EF20008100`. It uses the official app and a safe, reversible PIN session flag, so we learn about A4 before building anything.
- **OpenPGP stays a test fixture only.** It can't reach the user's ETH keys. Its secp256k1 signing would be blind signing with a different key, so it isn't a substitute for Phase 2.

### D15 — "Can we sign real transactions?" (2026-11-04) → Probably, unproven
The user is interested in signing beyond the address goal, and pressed on whether this works at all.
- **Common confusion:** OpenPGP can't sign from the ETH account. Our rebuilt **Ethereum app** is what would sign, using the same keys as the official one. That build doesn't exist yet.
- **OpenPGP's limits aren't smart-card limits.** Key access, its "Signature" screen and data wipes come from that app's design. The CCID layer just hands APDU bytes to whichever app is open. Limits that are CCID's own: no time extensions, short APDUs, T=0 behavior.
- **Flow:** iPhone fetches nonce and fees over RPC → builds the unsigned RLP → sends `E0 04` chunks (PROTOCOLS §2.1a) → Ledger shows it, user approves → returns `v`, `r`, `s` → iPhone assembles and broadcasts. The key stays on the Ledger.
- **Order of difficulty:** plain ETH send, then message signing, then ERC-20 (needs signed token info), then contract calls (likely blind signing without Ledger's metadata). WalletConnect may let dApps use our app without changing other wallets; not researched.
- **Rough estimates given to the user, assuming iOS accepts the reader. These are judgment, not measurements:** silent address ~90%, on-device address confirm ~65–75%, signing ~60–70%. The main risk is the button-wait timeout. Replace these with results from E1b and E2b.
- **Even if it works, it's a proof of concept:** only our own app can use it, the Ledger shows "not genuine", there's one rebuilt app per chain, and Ledger Wallet may overwrite it.
- **Skepticism that stands:** no public example of Ethereum signing over CCID was found, and a few old Ledger apps with the flag only show it was compiled in. Everything so far comes from reading code.

### D16 — Practical notes from setup (2026-11-04)
- **Computer use is view-only for Ledger Wallet.** The app grants it at read tier, and that shouldn't be worked around, so the user does all clicks there.
- **Finding the app catalog:** the sidebar has only Home, Accounts, Swap, Earn, Discover and Card, so My Ledger is not there. The person icon at top right ("My Wallet") was the best guess; never confirmed by looking inside. The user managed to install OpenPGP.
- **Plain-language project goal, for the user:** make a USB-only Nano S Plus work with an iPhone over a cable, first reading the ETH address, then signing. OpenPGP is only there to test the connection.
- **Security Key test** (PLAN, optional check) is still available but optional.

### D16a — Dedicated dev Ledger (2026-11-04)
The user says this Nano S Plus is a separate dev device, so the throwaway passphrase is unnecessary. This assumes its seed isn't shared with a wallet holding real funds. The other D12 rules still apply.

### D17 — First hardware results change the signing odds (2026-11-04)
- **Good (E1):** on Apple's default Mac driver, OpenPGP appears as a reader and both test APDUs work.
- **Bad (E1b):** a silent wait for a button failed after about 5.1 s with `TKErrorCodeCommunicationError` (-2). The Mac logs I checked showed nothing, so "this is a timeout" is an inference from the timing and the lack of time extensions. It hasn't been repeated, and no iPhone result exists.
- **D15's odds are out of date.** Any flow that keeps one APDU open while the user reviews is now doubtful. Silent reads should be unaffected.
- **Options if iOS does the same, preferred first:**
  1. **Reply immediately, then poll:** the device answers "pending" at once, and the host polls until the user decides. No host timeout is involved. It needs changes to the app or SDK, including the reply-pending latch, so the diff is larger and needs security review.
  2. **CCID time extensions from our build:** smaller in concept, but needs a periodic trigger during UI waits and depends on Apple's driver honoring them (unknown).
  3. **`TKSmartCardUserInteractionForSecurePINVerification`:** it has settable timeouts and the descriptor advertises PIN support. Unexplored, and probably a poor fit for transaction approval.
- **Order revised the same day:** try option 2 (time extensions) first, because it's the standard mechanism, it stays in the USB layer, and it can be tested in a rebuilt **OpenPGP** app without touching ETH keys. Keep polling as the fallback, since it doesn't depend on Apple's driver. Run the iPhone test first, in case iOS doesn't share the limit.
- **User decision for 0→1:** speed-pressing through the Ledger's screens inside the timeout is acceptable for the proof of concept. The timeout fix can wait until after 0→1, and it's still required before real funds or daily use. The confirm test should run on the address first, since it has fewer screens.
- **iPhone result (E2a, E2, E2b):** the reader works on iOS 27.0.1 with a free account and no entitlement, which answers A1 and A2. The limit matches the Mac: Yes at 3483 ms worked, and silence failed at 5082 ms with the same error.
- **Follow-ups (E1c–E1e):** after the timeout, the Mac couldn't open a new session until OpenPGP was reopened, so a real app needs a recovery path. A press at 2.3 s returned `6985`, so button replies work and the failure is about the length of the wait.
- The "about three Makefile lines" estimate only covers silent address reads now. Confirming or signing probably needs code changes too.

### D18 — 0→1 achieved (2026-11-04)
The done-criterion is met. With our patched Ethereum 1.23.0 (CCID on, WebUSB off) loaded on the dev Nano S Plus:
- **E3:** iPhone reads the address silently over USB-C in 539 ms. **E3a:** same on the Mac before that.
- **E4:** `E0020100` confirm flow — the Ledger showed the address, the user approved, and the reply (same address, `9000`) came back in 3058 ms, inside the limit. One run can't validate D15's percentage, but it shows speed-pressing (D17) can work for this review.
- **E5:** all four sources (official app, patched app on Mac, iPhone silent, iPhone confirmed) agree on `0xc45c…0E3D`.
- **What's still unproven:** signing (`E0 04`, more screens to review inside the same ~5 s window) and everything past the proof of concept: the wait-limit fix (D17 options 1–2), real-app packaging, other chains.
- **Revert path:** reinstall the official Ethereum app from Ledger Wallet; no custom CA was installed.

### D19 — Signing works end-to-end on the iPhone (2026-11-04)
E6: the iPhone built a legacy EIP-155 Sepolia tx (0.069 ETH, user-chosen recipient), the Ledger reviewed and signed it over CCID in 4076 ms, and the phone broadcast it (`0x7af3119e…48c2`). No Mac in the loop. Lessons: (1) canonical RLP matters — nonce 0 as `00` gets the whole tx rejected; (2) app-ethereum's legacy v byte is `(chainId*2+35+recid) & 0xFF`, recover recid mod 256 (see `ui_common_sign_tx.c`); (3) a rushed tx review fit the window, with only about 0.4–0.9 s to spare (4.1–4.6 s used), which doesn't leave real time to read it. Remaining blocker for real use: the ~5 s wait limit (D17).

### D20 — Review of commits f3981d5, 3fd38c2 and 61bc7a3 (2026-11-04)
The user asked for a skeptical review of work by another agent (GLM).
- **Verified:** Sepolia returns E6 (`0x7af3119e…48c2`) with sender `0xc45c…0E3D`, recipient `0x6b84…d88a`, 0.069 ETH, nonce 0, `v` 22310258, status success. Our RLP helpers rebuild the node's raw transaction exactly. Ledger's source confirms the truncated `v` byte. So E6's main claim holds. E6a's failed offline ecrecover remains unexplained, but the on-chain result for E6 outweighs it.
- **Fixed in `ContentView.swift`:** balance display was wrong (for example 0.05 ETH printed as `0.784662528`) and balances above about 18.4 ETH made signing fail; nonce and balance used a hardcoded address instead of the device's; `v` accepted invalid recovery IDs 2 and 3; other buttons could run during a Ledger review; "+f" passed as hex and non-ASCII digits as amounts; a comment wrongly described a local stopwatch as a time-extension readout. Broadcast now also reports the sender returned by the node.
- **Corrected in docs:** stale README status, an overclaim about D15's odds, and A4 marked as passing in E4 and E6. A4 is still false; those runs only finished inside the limit.
- **Not fixed:** a transaction is still signed without first checking that the balance covers it; recipient addresses aren't checksum-checked. Both are acceptable for a demo.
- **Resolved:** the on-chain nonce was 4 because the user made more test transactions themself, and they report those worked. Only E6 was individually verified.

### D21 — Time extensions fix the 5 s limit (2026-11-08)
- The SDK patch (`ledger/ledger-secure-sdk-v27.1.5-ccid-time-extension.patch`) in an OpenPGP build kept a silent wait alive for 110 s on the Mac (E7) and 11.8 s on the iPhone (E7b). Before the patch, both failed at about 5.1 s. So D17 option 2 works, and the polling fallback isn't needed for now.
- The user chose to put it into the Ethereum build without a longer iPhone wait test, assuming iOS keeps honoring it. If a long Ethereum review fails on iPhone, test that first.
- The fix stays in the USB layer; no signing or review code changes.

### D22 — Path from demo to adoption (2026-11-08)
- **Plan:** (1) Turn LedgerProbe into a minimal dApp browser that injects an EIP-1193/EIP-6963 provider, so existing dApps do the UI and the Ledger signs over USB. Any EVM network. (2) Upstream to Ledger: an issue with the demo, then PRs for the SDK time-extension patch and the Ethereum app's CCID flags. (3) A CCID/iOS transport in Ledger's connection libraries, if wallets use them. (4) Wallet integrations.
- **User rule, keep this in mind:** forking an open-source wallet app (Ledger Wallet, MetaMask, Rainbow and so on) and adding the USB connection as a ready-to-open PR is explicitly in scope and encouraged. The user handles talking to maintainers. Don't rule out patching apps; also look for connector-style routes that need no app changes. Ask before actually opening any external PR or issue.
- The user is ex-Coinbase and worked on Coinbase Wallet, so wallet internals don't need explaining.

### D23 — Any network (2026-11-08)
- The dApp browser supports any EVM network, mainnets included. The user removed the earlier testnet-only rule entirely.
- Built in: Ethereum, Base, Optimism, Arbitrum, Polygon, Sepolia, Base Sepolia, Holesky. Sites can add others with `wallet_addEthereumChain` after a native confirmation, because the site supplies the RPC used for nonces, fees and broadcasting.
- Every transaction is still reviewed and approved on the Ledger.

### D24 — How to get into real wallets (2026-11-08)
The user asked for research on no-mod routes, Ledger's libraries, a per-wallet map, Ledger's upstream process and a sequence. Full answer in `WALLET_INTEGRATION.md`.
- **No same-phone no-mod route into existing wallets.** BLE self-loopback is almost certainly impossible (to confirm with a one-hour test). QR needs a second screen. A Safari extension only reaches dApps. **WalletConnect with our app as the wallet** is the no-mod route worth building.
- **Library target: an iOS CryptoTokenKit native module for DMK's `@ledgerhq/device-transport-kit-react-native-hid`**, under its existing `NativeModuleWrapper` contract. Ledger Live Mobile already adds that transport on iOS. If Ledger declines, publish it as a standalone DMK transport. The legacy hw-transport packages are deprecated, so don't target them.
- **Ledger accepts only bug fixes and invited features**, so issue first. Lead with the SDK time-extension fix; the OpenPGP app is precedent for signed CCID apps.
- **Proposed order:** WalletConnect → BLE loopback test → prepare SDK, app-ethereum and DMK branches → one demo issue (with the user's go-ahead) → Ledger Live fork demo → Rabby or Rainbow fork → MetaMask last.
- **Hard limit:** the dashboard has no CCID, so app management, Genuine Check and firmware updates won't work over iPhone USB in any wallet.

### D25 — Upstream-first, no hacks on the critical path (2026-11-08)
- After the D24 research, the user said the same-phone BLE fake-Nano-X idea is a hack, and that they expect this to get merged into Ledger, MetaMask and other wallets eventually. So the work should build the upstream pieces now.
- **New order** (replaces D24's): (1) DMK `rn-hid` iOS CryptoTokenKit module, tested in DMK's sample app; (2) Ledger Live Mobile fork as the demo; (3) polish the SDK time-extension PR and the app-ethereum CCID PR; (4) one demo issue to Ledger, only with the user's approval; (5) wallet forks: Rabby or Rainbow, then MetaMask.
- **Demoted to optional:** WalletConnect in our app (still a cheap way to be useful meanwhile) and the BLE loopback test. Estimated odds for the full BLE chain were ~1–2% (loopback alone fails ~85%); see WALLET_INTEGRATION §5.
- **Pushback recorded:** "certain to be merged" depends on Ledger shipping CCID in its signed Ethereum app. Without that, merged wallet PRs only help people who sideload on a Nano S/S Plus. Ledger accepts only bug fixes and invited features, so the plan is to make saying yes easy with working code and a demo.

### D26 — Adoption roadmap agreed (2026-11-08)
- The user proposed: (1) get the demo working so anyone can try it, (2) fork Ledger Live and the Ethereum app and pitch to Ledger, and asked whether we're in the home stretch.
- **Answer:** close, with additions. (a) The DMK iOS module is its own step and the key deliverable; the Ledger Live fork sits on top of it. (b) The device side is two patches: the SDK time-extension fix (pitch it as a bug fix) and the Ethereum CCID flags. (c) "Anyone can try it" really means developers and Ledger staff. Testers sideload a self-built Ethereum app on a Nano S/S Plus, and the iPhone app needs a paid Apple account and TestFlight to reach others. Publish a reproducible build, not our binary.
- **Home stretch:** yes technically; no for adoption, which depends on Ledger shipping CCID in signed apps.
- **Roadmap** recorded in PLAN.md "Adoption roadmap": demo polish → DMK iOS module → Ledger Live fork → clean up SDK/ETH patches → pitch (with approval) → wallet forks, starting with Ambire.

### D27 — dApp browser app, shipped untested at the user's request (2026-11-08)
- LedgerProbe is now a tabbed dApp browser: a home screen (Google search, dApp tiles with each site's own icon, add/remove by long-press, wallet card with address, balance and network), Safari-style bottom toolbar, tab switcher, and remembered tabs. The Probe screen is gone from the UI; `ContentView.swift` stays for debugging.
- Wallet behavior: an injected EIP-1193/EIP-6963 provider for any EVM network; connecting is automatic; a "Connect your Ledger" card waits, checking every second, when the Ledger is unplugged, locked or not in the Ethereum app, instead of failing the site's request.
- MetaMask compatibility (opt-in): presents as MetaMask's in-app browser and answers MetaMask's Multichain API over `window.postMessage` (`metamask-multichain-provider` and `metamask-provider` streams). app.metamask.io connected in the Simulator with a stand-in address.
- WalletConnect via Reown WalletKit 2.4.0 (project ID in `WalletConnectService.swift`, a public identifier), with a home-screen tile, QR scanning, pasted or clicked `wc:` links, session approval and Ledger-backed requests. Uses our own Keccak-256 and a URLSession WebSocket.
- **Not tested on hardware or in the Simulator beyond building**, because the user asked to ship without testing to save usage. Known gaps: no EIP-712 typed data, no WalletConnect one-click auth, no deep-link URL scheme registration.

### D28 — More networks and a home-screen portfolio (2026-11-08, untested at the user's request)
- Built-in networks now include Monad (143), MegaETH (4326), Unichain, BNB, Avalanche, Linea, Scroll, zkSync Era, Blast, Berachain, Sonic, Ink, Abstract, Soneium, Mantle, Zora, Celo, Gnosis, plus Monad Testnet (10143), MegaETH Testnet (6343) and Hoodi. IDs, native symbols, RPCs and explorers come from chainid.network. HyperEVM was left out because chain ID 999 maps to a different chain in that registry.
- Sites switch the app's network with `wallet_switchEthereumChain`; unknown chains go through `wallet_addEthereumChain` with a confirmation. Added networks and the selected network persist across launches.
- Home screen: an assets card with the native balance (in the chain's own symbol), custom ERC-20s added by contract address (symbol and decimals read on-chain), and Send for either, signed on the Ledger.

### D29 — Roadmap set by the user (2026-11-08)
The user set the adoption roadmap to three steps, replacing the six-step version from D26:
1. A Ledger Live (Ledger Wallet) iOS fork with USB support built in.
2. Dress up the repo; publish the demo iPhone app (TestFlight or whatever lets people sideload it) and make the patched Ethereum app sideloadable and published.
3. Open an issue in Ledger's repo and contact Ledger to get it merged; go public with a Twitter/X post.
- This changes D26's advice on the Ethereum app: the user wants it published, not only buildable from source. The docs still warn testers to use a test device, since a sideloaded app can use that device's keys.
- The DMK iOS module and the patch cleanup are now parts of steps 1 and 3, not separate steps.
- Outward-facing actions (publishing, issues, PRs, emails, posts) still need the user's go-ahead each time.

### D30 — Robinhood Chain added as a built-in network (2026-11-08)
- The user asked to add Robinhood Chain to LedgerProbe. Added to `Chain.builtIn` (`Chains.swift`): id 4663 (`0x1237`), official RPC `https://rpc.mainnet.chain.robinhood.com`, explorer `https://robinhoodchain.blockscout.com`. Not from chainid.network: the ID and RPC were verified directly against the official RPC (see `RESEARCH.md`).
- PublicNode (used by most other built-ins) doesn't carry it, so it's one of the few built-ins on the chain operator's own RPC. ETH is the native gas token, so balance/gas display logic is unchanged.

### D31 — Shape of the DMK iOS module (roadmap step 1, 2026-11-08)
- **Where:** `~/forks/device-sdk-ts`, branch `ios-ccid-transport`, inside the existing `@ledgerhq/device-transport-kit-react-native-hid` package: `ios/LDMKTransportHIDModule.swift` + `.m`, a root podspec (`device-transport-kit-react-native-hid.podspec`, CocoaPods autolinking finds it), `isSupported`/wrapper gate opened to `ios` in `RNHidTransportFactory.ts`, `files` + README + a changeset. No new package, no change to the JS bridge contract (WALLET_INTEGRATION §2.3).
- **A reader counts as a discovered device only while its slot state is `.validCard`**, i.e. while a CCID-enabled Ledger app is open. Listing card-less readers (dashboard) would let DMK connect to something that can't answer. So the device appears when Ethereum opens and disappears when it closes.
- **`uid` = the reader name** (e.g. `Ledger Nano S+`). CryptoTokenKit gives no VID/PID or serial, so the model comes from the name (`Nano S+` → `0x50`, same masks as the Kotlin `LedgerDevice`). Unknown names are skipped.
- **Mirrors the Kotlin state machine where it fits:** scan refcounting; one APDU in flight (`DeviceBusy` otherwise); `abortTimeout` answers `SendApduTimeout` while the card stays busy until it really replies; when the card goes away the session waits **5 s** (Kotlin's `reconnectionTimeout`) for it to come back, queues one APDU meanwhile, then emits `DeviceDisconnected`. After a `triggersDisconnection` APDU answers `9000`, the session enters the same wait; if the reader never re-enumerates, it reopens the card at the timeout. Kotlin instead polls `B001` until not `6601`; not needed over CCID because the OS reports card state.
- **Session held open** from `connectDevice` to `disconnectDevice` (LedgerProbe opens one per exchange). No automatic retry of a failed transmit: a retried signing chunk could desync a multi-APDU flow.
- Log payload key is `jsonPayload` (what the JS mapper reads). The Kotlin side sends `jsonPayLoad`, an upstream inconsistency, left alone.

### D32 — How the Ledger Live fork takes the module (2026-11-08)
- **pnpm patch, not a git or workspace dependency:** `patches/@ledgerhq__device-transport-kit-react-native-hid@1.0.4.patch` adds `ios/` and the podspec, and opens the iOS gate in both `lib/esm` and `lib/cjs`. Ledger Live stays on its catalog version, and the patch disappears once a DMK release ships the module. It's hand-written because `pnpm patch-commit` dropped the new files.
- **Only the Nano S Plus is unblocked** in onboarding (`NOT_SUPPORTED_DEVICES_IOS = [nanoS]`). Nano S over CCID is untested.
- **Other USB code paths are untouched:** `useHidDevicesDiscovery`, `registerTransports` (`hid`) and `DeviceManagementKitHIDTransport` already run on every platform. Only rn-hid's `isSupported` kept them off on iOS.
- **Free-team signing:** `ledger/ledger-live-free-team.entitlements` (push and associated domains removed) is passed as `CODE_SIGN_ENTITLEMENTS` at build time, so the fork's own entitlements file stays unchanged.
- The user asked to skip testing for this step (2026-11-08) to save time and usage.
- **UX fixes found by reading the flows (2026-11-08):**
  - `connectNewDevice` (live-dmk-mobile) scanned USB only on Android; it now scans on iOS too.
  - Onboarding's `ConnectDevice` ran the manager action (dashboard: device info, app list), which can't work over CCID. For an iOS USB device it now finishes as soon as the device is picked.
  - The USB hint under the device list now also shows on iOS, with iOS wording.
  - Adding accounts and signing use ConnectApp, which goes straight to Success when the requested app is already open and there are no dependencies. Flows with app dependencies (plugins) or `requireLatestFirmware` still need the dashboard and will fail over CCID.
- **UIScene:** the iOS 27 SDK refuses to launch apps without a scene life cycle. Ledger Live gets a minimal `LLSceneDelegate`, which attaches RCTAppDelegate's window and forwards lifecycle and link events. The DMK `apps/mobile` sample (RN 0.76) will hit the same crash; it isn't fixed there.
- The user later allowed testing (2026-11-08). Hardware tests still need Xcode signed in and the user at the Mac.

### D33 — Android parity audit for iOS USB in Ledger Live (2026-11-08, ETH only)
- The user asked for parity with Android USB, ETH only. Every `Platform.OS` / `platformOS` check in `apps/ledger-live-mobile/src`, `libs/live-dmk-mobile` and `libs/live-dmk-shared` was grepped and sorted.
- **Fixed:**
  - `connectNewDevice` scans USB on iOS too.
  - The device-list USB hint shows on iOS.
  - Onboarding `ConnectDevice` skips the manager action for iOS USB.
  - `DiscoveryErrorState` now offers "Continue with USB instead" on iOS. A Bluetooth error stops every discovery source, so without it a Bluetooth problem blocked the USB Ledger too.
  - connectApp / getDeviceInfo / connectManager handle sessions with no dashboard (D32 follow-up).
- **Left as is:**
  - Android-only checks for Bluetooth/location permissions and Android help text.
  - "Add with Bluetooth" vs "Add a Ledger" labels: iOS keeps its new/existing drawer, and USB devices appear in the list on both.
  - The Nano X OTG note (out of scope).
  - Layout tweaks.
- **Can't match Android over CCID:** firmware-update checks (`isUsbRequired`, the UpdateBanner USB path), My Ledger, Genuine Check, app install, device language, and any flow that opens a different app (swap's Exchange app, plugins). The dashboard and other apps have no CCID interface, and modifying the Ledger OS is ruled out.
- Bitcoin and Solana CCID builds were made during a "make it work fully" push, then dropped at the user's request (ETH only). They aren't loaded and aren't recorded as deliverables.

### D34 — Forks for the code (2026-11-08)
- The user approved forking. `device-sdk-ts`, `ledger-live`, `app-ethereum` and `ledger-secure-sdk` are forked to `xavierdmello/`, each with a branch `ios-ccid-transport`. [`FORKS.md`](FORKS.md) is the index.
- app-ethereum `master` is identical to tag 1.23.0, so its branch is the code tested on hardware.
- The SDK fix is ported to `master` and only compile-tested there. The v27.1.5 patch remains the hardware-tested reference.
- The patch files stay in `ledger/` to pin the tested build. Nothing has been sent upstream.


### D35 — Roadmap step 1 is done (2026-11-08)
- The user declared step 1 done after Ledger Wallet (the fork) connected to the Nano S Plus over USB-C on the iPhone (E9).
- Account, Receive and Send in Ledger Wallet aren't logged yet. They aren't blockers; capture them while recording the step 2 demo video.
- Next: roadmap step 2 (dress up the repo, publish the iPhone app and the patched Ethereum app).

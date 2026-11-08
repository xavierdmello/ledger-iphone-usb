# ledger-ios-usb

Connect a **USB-only Ledger** (Nano S Plus; also Nano S) to an **iPhone over a USB cable** — no Bluetooth, no jailbreak, no MFi chip.

**Status (2026-11-04): 0→1 works.** An iPhone 16 Plus app reads the real ETH address from a Nano S Plus over a USB-C cable — silently in 539 ms, and confirmed on the Ledger's own screen in 3.1 s — matching the official app. No Bluetooth, jailbreak, adapter or paid developer account. A small patch to Ledger's USB code adds CCID time extensions, so reviews are no longer limited to about 5 s (EXPERIMENTS E7, E7b, E8). The iPhone has also signed and broadcast a Sepolia test transfer (EXPERIMENTS E6). The demo app is now a dApp browser with WalletConnect (2026-11-08). Next is roadmap step 1, a Ledger Live fork; see "Adoption roadmap" in [`docs/PLAN.md`](docs/PLAN.md).

## The idea in one paragraph

iOS has no generic USB API for apps, but since iOS 16 it lets apps send raw APDUs to **USB smart-card (CCID) readers** through CryptoTokenKit. Ledger apps define their own USB interfaces, and Ledger's SDK already ships a CCID class: a few Makefile lines (`ENABLE_USB_CCID = 1` plus related flags, see `docs/RESEARCH.md` §3.8) make a Ledger app appear to the iPhone as a smart-card reader with a card inserted. The APDU bytes are identical to what Ledger Live sends over HID on a Mac — we swap the transport, not the protocol. Ledger's official **OpenPGP** app already does CCID, so the first test needs no build at all.

## Docs

| File | What's in it |
|---|---|
| [`docs/PLAN.md`](docs/PLAN.md) | The 0→1 plan: phases, done-criterion, assumptions + tests, fallbacks, inputs needed |
| [`docs/RESEARCH.md`](docs/RESEARCH.md) | All research findings with confidence tags (iOS constraints, USB classes, Ledger SDK internals, Ledger Live internals, jailbreak/TrollStore, hardware) |
| [`docs/IDEAS.md`](docs/IDEAS.md) | Every route considered (≈50), ranked, with status and reasons |
| [`docs/DECISIONS.md`](docs/DECISIONS.md) | Q&A / decision log with reasoning (why CCID, why not the stock ETH app, same-account proof, UX trade-offs, …) |
| [`docs/PROTOCOLS.md`](docs/PROTOCOLS.md) | Byte-level reference: APDUs, HID/BLE framing, Ledger Live proxy protocol, CCID descriptor |
| [`docs/PRIOR_ART.md`](docs/PRIOR_ART.md) | GitHub/web prior art, negative results, full search log |
| [`docs/SOURCES.md`](docs/SOURCES.md) | Every source URL |
| [`docs/EXPERIMENTS.md`](docs/EXPERIMENTS.md) | Hardware test log (fill in as you go) |
| [`docs/RUNBOOK.md`](docs/RUNBOOK.md) | Rebuild, load and install commands; hardware test checklist; roadmap step 1 setup |
| [`docs/WALLET_INTEGRATION.md`](docs/WALLET_INTEGRATION.md) | How to get USB support into Ledger Live (DMK) and other wallets |
| [`snippets/ccid-probe/`](snippets/ccid-probe/) | Untested reference code: iOS SwiftUI probe, Mac Swift + Python checks |

## Safety

Use a throwaway BIP39 passphrase for early tests, never install a custom CA on the Ledger, always verify on the Ledger screen, and never commit seeds/PINs/passphrases. See [`docs/DECISIONS.md`](docs/DECISIONS.md) D12.

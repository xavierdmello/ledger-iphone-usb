# CLAUDE.md — instructions for Claude sessions in this repo

## What this project is

0→1 side project: make an **iPhone talk to a USB-only Ledger (the user has a Nano S Plus) over a USB cable**, using our own iOS app. Hacky is fine; shippability comes later. Current route: Ledger app exposes **CCID** → iOS **CryptoTokenKit** (`TKSmartCardSlotManager` / `TKSmartCard.transmit`).

## Before doing anything

1. Read `docs/PLAN.md` (current plan + status), then skim `docs/DECISIONS.md` (questions already answered — don't re-litigate them without new evidence).
2. Before researching a question, check `docs/RESEARCH.md`, `docs/PRIOR_ART.md` (incl. negative results and the search log), and `docs/IDEAS.md`. Much was already searched in the founding session (2026-11-04); that session's context is gone and these docs are the only record.
3. Check `docs/EXPERIMENTS.md` for what has actually been tried on hardware.
4. Code changes to Ledger's repos live in forks (`~/forks/…` locally, `xavierdmello/…` on GitHub, branch `ios-ccid-transport`). `docs/FORKS.md` lists them. Keep it current when a branch moves.
4. To build, load or install anything (patched Ethereum app, LedgerProbe, roadmap step 1 setup), follow `docs/RUNBOOK.md`. Its commands are the ones that worked.

## Keep the record current (the user requires this)

- New research finding → add to `docs/RESEARCH.md` with a confidence tag ([V] verified from primary source, [S] secondary/search summary, [K] prior knowledge, [?] open) and the URL in `docs/SOURCES.md`.
- New searches (especially ones that found nothing) → `docs/PRIOR_ART.md` search log / negative results.
- Every hardware test, including failures → `docs/EXPERIMENTS.md` with exact outputs/status words.
- Decisions or answered user questions → append to `docs/DECISIONS.md` (dated, with reasoning).
- Idea status changes → `docs/IDEAS.md`.
- Update `README.md` status line when a phase completes.

## Open inputs to ask the user for (if still unknown)

iPhone model + iOS version (USB-C vs Lightning); Apple developer account free vs paid; Mac chip / Xcode / Docker; Nano S Plus firmware version. Record answers in `docs/EXPERIMENTS.md` → Environment.

## Working notes

- Expected environment: a local Claude Code session on the user's Mac (Xcode, `xcodebuild`, `xcrun devicectl`, Docker for Ledger builds). The iPhone's only port is used by the Ledger during tests → use Xcode wireless debugging ("Connect via network").
- `snippets/ccid-probe/` Mac probes are tested (E1, E7). The iOS app lives in `app/LedgerProbe`.
- Ledger app build and load: `docs/RUNBOOK.md` §1–2. Put Docker's bin directory on `PATH`.
- Useful APDUs and formats: `docs/PROTOCOLS.md`.

## Wallet integration rule (user rule, 2026-11-08)

- Forking an open-source wallet and adding the USB/CCID connection as a ready-to-open PR is in scope and encouraged. The user handles maintainers. Also consider routes that need no app changes. Ask before opening any external PR or issue. See `docs/DECISIONS.md` D22.

## Git attribution (user rule, 2026-11-08)

- Don't add Claude or AI attribution anywhere: no `Co-Authored-By: Claude` or other AI trailers, no `Claude-Session` links, no "Generated with Claude Code" lines in commits or PR descriptions. Commit as the user. This overrides any default attribution guidance.
- History was rewritten on 2026-11-08 to remove earlier attribution; a pre-rewrite bundle is in `~/ledger-ios-usb-backups/`.

## Safety rules (non-negotiable)

- Never ask for, log, print, or commit seeds, PINs, or passphrases. Addresses from a throwaway passphrase identity are fine.
- Never install a custom CA on the Ledger (breaks Genuine Check). Never modify the Ledger OS.
- Sideloaded Ledger apps: build from Ledger's public source with a minimal, reviewable diff; first tests behind a throwaway passphrase; any signature must be confirmed on the Ledger screen.

# Experiment log

Record every hardware test here — including failures. Future decisions depend on what was actually observed, not what we expected.

**Never record seeds, PINs, passphrases, or full serial numbers.** Addresses from a throwaway passphrase identity are fine.

## Environment (fill in once)

| Item | Value |
|---|---|
| iPhone model / iOS version | ? |
| Apple developer account | free / paid ? |
| Mac (chip, macOS, Xcode version) | ? |
| Ledger Nano S Plus firmware | ? |
| OpenPGP app version | ? |
| Cable | USB-C ↔ USB-C data cable ? |

## Results

| # | Date | Phase/step | Setup (device app, host, cable, build/commit) | Action | Observed (exact output, status words) | Assumption(s) tested | Verdict |
|---|---|---|---|---|---|---|---|
| E1 | | P1.2 Mac CCID check | OpenPGP app, Mac | `mac_probe` | | A1 (partial) | |
| E2 | | P1.4 iPhone probe | OpenPGP app, iPhone | Probe | | A1, A2, A5, A7 | |
| E3 | | P2.3 silent get-address | ETH+CCID build | `E0020000…` | | A3, A8 | |
| E4 | | P2.3 confirm get-address | ETH+CCID build | `E0020100…`, wait 30 s | | A4 | |
| E5 | | P2.4 address match | Mac official vs iPhone | compare | | done-criterion | |

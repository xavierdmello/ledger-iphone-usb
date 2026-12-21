# Ledger on iPhone over USB

<!-- HERO IMAGE: iPhone + Nano S Plus connected by a USB-C cable -->

**Use your Ledger Nano S Plus on iPhone over USB-C**

<!-- DEMO VIDEO -->

## How to use

You need a USB-C iPhone (iPhone 15 or newer) and a USB-C cable.

1. **Install the modified Ethereum app on your Ledger** from a Mac or Linux computer. Quit Ledger Wallet, plug in the Ledger, unlock it, then run:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/main/ledger/install.sh | bash
   ```

2. **Install Ledger Wallet USB on your iPhone** with [SideStore](https://sidestore.io). It's Ledger Wallet (Ledger Live) with USB support added, unofficial. In SideStore, go to **Sources → +**, paste this URL, then install it from the source:
   ```
   https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/main/source.json
   ```
3. **Plug the Ledger into your iPhone**, unlock it, and open the Ethereum app.
4. **Open Ledger USB** (its name on your home screen) and connect your Ledger. Add your Ethereum accounts, then send, receive and use dApps as in Ledger Wallet, confirming each step on the Ledger.

Over USB, My Ledger (app installs, Genuine Check, firmware updates) doesn't work yet. Use Ledger Wallet on a computer for those.

## FAQ

### How do I use a Ledger Nano S Plus on iPhone?

Follow [How to use](#how-to-use) above.

### Does Ledger Wallet (Ledger Live) work with a Nano S Plus on iPhone?

The official Ledger Wallet app doesn't support it yet, which is why I made this patch. Hopefully Ledger adds official support for this in the future.

### How does it work?

iPhones can talk to USB **smart-card readers**. A small change to the Ledger's Ethereum app makes the iPhone see the Ledger as one. You still approve everything on the Ledger's screen.

### Is it safe?

Your keys stay on the Ledger, and you confirm every signature on it. For now it needs a **modified Ethereum app**:

> [!WARNING]
> - Ledger shows it as **not genuine** when you install it.
> - It replaces the official Ethereum app; reinstall that from Ledger Wallet any time. Ledger Wallet may offer to "update" it, which also removes USB support.
> - It can sign for your Ethereum accounts, so only install a build you trust. It's built from [Ledger's public source](https://github.com/LedgerHQ/app-ethereum) with a [small patch](ledger/), and its SHA-256 is checked on install.
> - Ledger Wallet USB is an unofficial build of Ledger Wallet, made from [this fork](https://github.com/xavierdmello/ledger-live/tree/ios-ccid-transport) with [this script](ledger/build-ledger-wallet-usb.sh). Your keys never leave the Ledger, and you check every address and signature on its screen.
> - **Use a spare Ledger, or a fresh passphrase with no real funds.**

If Ledger ships this officially, these caveats go away.

### Why does this exist?

To prove it works, so Ledger ships it in the official app.

### How can I help get this shipped?

- ❤️ Like and repost the announcement on X: *link coming soon*
- 👍 Upvote the request on Ledger's GitHub: *link coming soon*
- 💬 Tell [@Ledger](https://x.com/Ledger) you want USB on iPhone

---

<sub>For developers: this repo has the install and build scripts and the Ledger patches. The changes are in forks of Ledger's code, ready to send to Ledger: [connection kit](https://github.com/xavierdmello/device-sdk-ts/tree/ios-ccid-transport) · [Ledger Wallet](https://github.com/xavierdmello/ledger-live/tree/ios-ccid-transport) · [Ethereum app](https://github.com/xavierdmello/app-ethereum/tree/ios-ccid-transport) · [Ledger SDK](https://github.com/xavierdmello/ledger-secure-sdk/tree/ios-ccid-transport). Not affiliated with Ledger.</sub>

# Ledger Nano S Plus on iPhone over USB-C

<!-- HERO IMAGE: iPhone + Nano S Plus connected by a USB-C cable -->

**Plug your Ledger into your iPhone with a USB-C cable and use it. No Bluetooth needed.**

Currently supported: **Ledger Nano S Plus**.

<!-- DEMO VIDEO -->

## How to use a Ledger Nano S Plus on iPhone

You need a USB-C iPhone (iPhone 15 or newer) and a USB-C cable. Both downloads are on the [releases page](https://github.com/xavierdmello/ledger-iphone-usb/releases).

1. **Install the modified Ethereum app on your Ledger.** Do this from a Mac or PC (read [Is it safe?](#is-it-safe) first).
2. **Install Ledger USB on your iPhone** with [AltStore](https://altstore.io) or [SideStore](https://sidestore.io).
3. **Plug the Ledger into your iPhone**, unlock it, and open the Ethereum app.
4. **Open Ledger USB.** Connect to any dApp in the built-in browser or through WalletConnect, and confirm each transaction on the Ledger.

## FAQ

### How do I use a Ledger Nano S Plus on iPhone?

It isn't official yet: the Nano S Plus has no Bluetooth, and Ledger Wallet on iPhone only connects over Bluetooth. This project shows it works over a USB-C cable.

- **Use it now:** follow [How to use a Ledger Nano S Plus on iPhone](#how-to-use-a-ledger-nano-s-plus-on-iphone).
- **Help make it official:** see [How can I help get this shipped?](#how-can-i-help-get-this-shipped)

### Does Ledger Wallet (Ledger Live) work with a Nano S Plus on iPhone?

Not yet. A modified Ledger Wallet connects over USB-C in our tests (see the demo video), but only Ledger can ship that. Until then, use Ledger USB.

### How does it work?

iPhones can talk to USB **smart-card readers**. A small change to the Ledger's Ethereum app makes the iPhone see the Ledger as one. You still approve everything on the Ledger's screen.

### Is it safe?

Your keys stay on the Ledger, and you confirm every signature on it. For now it needs a **modified Ethereum app**:

> [!WARNING]
> - Ledger shows it as **not genuine** when you install it.
> - It replaces the official Ethereum app; reinstall that from Ledger Wallet any time.
> - **Use a spare Ledger, or a fresh passphrase with no real funds.**

If Ledger ships this officially, these caveats go away.

### Why does this exist?

To prove it works, so Ledger ships it in the official app. This isn't an unofficial wallet; the demo app is just proof.

### How can I help get this shipped?

- ❤️ Like and repost the announcement on X: *link coming soon*
- 👍 Upvote the request on Ledger's GitHub: *link coming soon*
- 💬 Tell [@Ledger](https://x.com/Ledger) you want USB on iPhone

---

<sub>For developers: the code changes live in forks, on branches named `ios-ccid-transport`: [Ledger's iOS connection kit](https://github.com/xavierdmello/device-sdk-ts/tree/ios-ccid-transport) · [Ledger Wallet](https://github.com/xavierdmello/ledger-live/tree/ios-ccid-transport) · [Ethereum app](https://github.com/xavierdmello/app-ethereum/tree/ios-ccid-transport) · [Ledger SDK fix](https://github.com/xavierdmello/ledger-secure-sdk/tree/ios-ccid-transport). The demo app is in [`app/LedgerUSB`](app/LedgerUSB). This project isn't affiliated with Ledger.</sub>

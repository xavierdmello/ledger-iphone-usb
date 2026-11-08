# Ledger on iPhone over USB

<!-- HERO IMAGE: iPhone + Nano S Plus connected by a USB-C cable -->

**Plug your Ledger into your iPhone with a USB-C cable and use it. No Bluetooth needed.**

Currently supported: **Ledger Nano S Plus**.

<!-- DEMO VIDEO -->

## FAQ

### How do I use a Ledger Nano S Plus on iPhone?

Not officially, yet. The Nano S Plus has no Bluetooth, and Ledger Wallet on iPhone only connects over Bluetooth. This project shows it works over a USB-C cable: in Ledger Wallet itself, in a Ledger USB demo app with a built-in dApp browser, and over WalletConnect, all signing with the Nano S Plus plugged straight into the iPhone.

You have two options:

- **Wait for it to go official, and help make that happen:** see [How can I help get this shipped?](#how-can-i-help-get-this-shipped)
- **Use it now:** install the modified Ethereum app on your Ledger and the Ledger USB app on your iPhone. See [Can I try it?](#can-i-try-it)

### How does it work?

iPhones can't talk to arbitrary USB devices, but since iOS 16 they can talk to USB **smart-card readers**. Ledger's own software already includes a smart-card mode, so a small change to the Ethereum app on the Ledger makes the iPhone see it as a smart-card reader. From there, the iPhone sends the Ledger the same commands it would get from a computer. Every transaction is still shown and approved on the Ledger's screen.

### Is it safe?

The idea is safe, and the way you try it today has trade-offs. Your keys never leave the Ledger, and you approve every signature on its screen, just like normal. But trying it today means installing a **modified Ethereum app** on your Ledger:

- Ledger shows it as **not genuine** when you install it.
- It replaces the official Ethereum app until you reinstall that from Ledger Wallet.
- A modified app has access to that device's keys. **Use a spare Ledger, or a fresh passphrase with no real funds.**

The modified app is Ledger's open-source Ethereum app with a three-line change, built from public source. If Ledger ships this officially, none of these caveats apply.

### Why does this exist?

To show Ledger that this works, so they ship it in the official Ethereum app and Ledger Wallet. Millions of Nano S Plus owners can't use their device with an iPhone today, and the fix is small. This isn't meant to become an unofficial side app. The demo app is just proof.

### How can I help get this shipped?

- ❤️ Like and repost the announcement on X: *link coming soon*
- 👍 Upvote the request on Ledger's GitHub: *link coming soon*
- 💬 Tell [@Ledger](https://x.com/Ledger) you want USB on iPhone

### Can I try it?

Yes, if you're comfortable sideloading:

1. Install the modified Ethereum app on your Nano S Plus from a Mac or PC. Get it from the [releases page](https://github.com/xavierdmello/ledger-iphone-usb/releases).
2. Install **Ledger USB** on your iPhone with [AltStore](https://altstore.io) or [SideStore](https://sidestore.io), using the `.ipa` from the [releases page](https://github.com/xavierdmello/ledger-iphone-usb/releases).
3. Plug the Ledger into the iPhone, unlock it, open the Ethereum app, and open Ledger USB.

You need an iPhone with USB-C (iPhone 15 or newer). Lightning iPhones with an adapter are untested.

---

<sub>For developers: the code changes live in forks, on branches named `ios-ccid-transport`: [Ledger's iOS connection kit](https://github.com/xavierdmello/device-sdk-ts/tree/ios-ccid-transport) · [Ledger Wallet](https://github.com/xavierdmello/ledger-live/tree/ios-ccid-transport) · [Ethereum app](https://github.com/xavierdmello/app-ethereum/tree/ios-ccid-transport) · [Ledger SDK fix](https://github.com/xavierdmello/ledger-secure-sdk/tree/ios-ccid-transport). The demo app is in [`app/LedgerUSB`](app/LedgerUSB). This project isn't affiliated with Ledger.</sub>

# Ledger on iPhone over USB

<!-- HERO IMAGE: iPhone + Nano S Plus connected by a USB-C cable -->

**Plug your Ledger into your iPhone with a USB-C cable and use it. No Bluetooth needed.**

Currently supported: **Ledger Nano S Plus**.

<!-- DEMO VIDEO -->

## FAQ

<details>
<summary><b>How do I use a Ledger Nano S Plus on iPhone?</b></summary>
<br>

It isn't official yet: the Nano S Plus has no Bluetooth, and Ledger Wallet on iPhone only connects over Bluetooth. This project shows it works over a USB-C cable.

- **Get it made official:** see *How can I help get this shipped?* below.
- **Use it now:** see *Can I try it?* below.

</details>

<details>
<summary><b>How does it work?</b></summary>
<br>

iPhones can talk to USB **smart-card readers**. A small change to the Ledger's Ethereum app makes the iPhone see the Ledger as one. You still approve everything on the Ledger's screen.

</details>

<details>
<summary><b>Is it safe?</b></summary>
<br>

Your keys stay on the Ledger, and you confirm every signature on it. For now it needs a **modified Ethereum app**:

- Ledger shows it as **not genuine** when you install it.
- It replaces the official Ethereum app; reinstall that from Ledger Wallet any time.
- **Use a spare Ledger, or a fresh passphrase with no real funds.**

If Ledger ships this officially, these caveats go away.

</details>

<details>
<summary><b>Why does this exist?</b></summary>
<br>

To prove it works, so Ledger ships it in the official app. This isn't an unofficial wallet; the demo app is just proof.

</details>

<details>
<summary><b>How can I help get this shipped?</b></summary>
<br>

- ❤️ Like and repost the announcement on X: *link coming soon*
- 👍 Upvote the request on Ledger's GitHub: *link coming soon*
- 💬 Tell [@Ledger](https://x.com/Ledger) you want USB on iPhone

</details>

<details>
<summary><b>Can I try it?</b></summary>
<br>

1. Install the modified Ethereum app on your Nano S Plus from a Mac or PC.
2. Install **Ledger USB** on your iPhone with [AltStore](https://altstore.io) or [SideStore](https://sidestore.io).
3. Plug in the Ledger, unlock it, open Ethereum, and open Ledger USB.

Both files are on the [releases page](https://github.com/xavierdmello/ledger-iphone-usb/releases). You need a USB-C iPhone (iPhone 15 or newer).

</details>

---

<sub>For developers: the code changes live in forks, on branches named `ios-ccid-transport`: [Ledger's iOS connection kit](https://github.com/xavierdmello/device-sdk-ts/tree/ios-ccid-transport) · [Ledger Wallet](https://github.com/xavierdmello/ledger-live/tree/ios-ccid-transport) · [Ethereum app](https://github.com/xavierdmello/app-ethereum/tree/ios-ccid-transport) · [Ledger SDK fix](https://github.com/xavierdmello/ledger-secure-sdk/tree/ios-ccid-transport). The demo app is in [`app/LedgerUSB`](app/LedgerUSB). This project isn't affiliated with Ledger.</sub>

# Ledger on iPhone over USB-C

Plug a Ledger Nano S Plus straight into your iPhone. The trick is getting the Ledger to show up as a USB smart card reader, a device iOS already knows how to talk to.

Ethereum is the first use case. Other USB devices that can present themselves as smart card readers could use the same approach.

## How to use

You’ll need a USB-C iPhone, a USB-C data cable and a Mac or Linux computer with Python 3 for setup.

### 1. Install the modified Ethereum app on your Ledger

Quit Ledger Wallet on your computer. Plug in your Nano S Plus, unlock it and leave it on the dashboard. Run these commands in Terminal and follow the prompts on your Ledger.

```sh
curl -fL https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/v1.0.1/scripts/install.sh -o install.sh
bash install.sh
```

This experimental app replaces the official Ethereum app. Your Ledger will say **not genuine**. Use a spare device with no real funds.

### 2. Install Ledger Wallet USB on your iPhone

[Set up SideStore](https://docs.sidestore.io/docs/installation/prerequisites) if you haven’t already. In SideStore, tap **Sources → +** and paste this URL.

```text
https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/main/source.json
```

Install **Ledger Wallet USB (unofficial)**. It appears as **Ledger USB** on your home screen.

### 3. Plug your Ledger into your iPhone

Unlock the Ledger and open **Ethereum** on it. On your iPhone, open **Ledger USB**, connect over USB and add your Ethereum account.

Use Ledger Wallet on desktop for app installs, Genuine Check and firmware updates. Reinstalling the official Ethereum app removes USB support.

## How it works

While Ethereum is open, Ledger Wallet uses Apple’s CryptoTokenKit to send commands over USB. The Ledger asks for extra time while you review a transaction so the connection stays open.

| Change | Review the code |
| --- | --- |
| Enable the smart-card interface in Ethereum | [app-ethereum](patches/app-ethereum.patch) |
| Keep the connection alive during approval | [ledger-secure-sdk](patches/ledger-secure-sdk.patch) |
| Send commands over USB from iOS | [device-sdk-ts](patches/device-sdk-ts.patch) |
| Connect, onboard and use the device in Ledger Wallet | [ledger-live](patches/ledger-live.patch) |

[Build from source](docs/building.md) · [Downloads](https://github.com/xavierdmello/ledger-iphone-usb/releases/latest) · [Report an issue](https://github.com/xavierdmello/ledger-iphone-usb/issues)

# Ledger on iPhone over USB-C

iPhone apps can’t talk directly to arbitrary USB devices. But iOS supports USB smart card readers. If you can make your device act like one, you can send it commands from an iPhone.

Ledger’s SDK already had smart card reader support. I enabled it in the Ethereum app and patched Ledger Wallet to use it. Now you can plug a Nano S Plus straight into your iPhone.

## How to use

You’ll need a Nano S Plus, a USB-C iPhone, a USB-C data cable and a computer with [Python 3](https://www.python.org/downloads/).

### 1. Install the modified Ethereum app on your Ledger

Download **[install.py](https://github.com/xavierdmello/ledger-iphone-usb/releases/download/v1.0.2/install.py)** to your computer. Quit Ledger Wallet, plug in your Nano S Plus and unlock it. Leave it on the dashboard.

Open a terminal in the folder where you saved the file.

**Windows (PowerShell)**

```powershell
py install.py
```

**macOS or Linux (Terminal)**

```sh
python3 install.py
```

Follow the prompts on your Ledger. This experimental app replaces the official Ethereum app and will show as **not genuine**. Use a spare device with no real funds.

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

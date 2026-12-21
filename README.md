# Ledger on iPhone over USB-C

Turns out you can get an iPhone to talk to a custom USB device by making the device emulate a smart card reader.

I got this working on my Ledger Nano S Plus.

The trick isn’t specific to Ledger. Would love to see what people build with it on a Raspberry Pi Pico or an Arduino!

## How to use

You’ll need a Nano S Plus, a USB-C iPhone, a USB-C data cable and a computer with [Python 3](https://www.python.org/downloads/).

### 1. Install Ethereum USB on your Ledger

Ethereum USB is a separate Ledger app that connects to your iPhone over USB-C and uses the same Ethereum accounts as the official app.

Download **[install.py](https://github.com/xavierdmello/ledger-iphone-usb/releases/download/v1.1.0/install.py)** to your computer. If the Ledger Wallet app is running on your computer, quit it. Plug in a spare Nano S Plus with no real funds and unlock it. Leave it on the dashboard.

Open a terminal in the folder where you saved `install.py`.

**Windows (PowerShell)**

```powershell
py install.py
```

**macOS or Linux (Terminal)**

```sh
python3 install.py
```

Look for **Ethereum USB** on the device. It shows as **not genuine** because Ledger didn’t sign it.

### 2. Install Ledger Wallet USB on your iPhone

[Set up SideStore](https://docs.sidestore.io/docs/installation/prerequisites) if needed. Tap **Sources → +** and paste this URL.

```text
https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/main/source.json
```

Install or update **Ledger Wallet USB (unofficial)** to 3.98.1. It appears as **Ledger USB** on your home screen.

### 3. Plug your Ledger into your iPhone

Unlock the Ledger and open **Ethereum USB** on it. On your iPhone, open **Ledger USB**, connect over USB and add your Ethereum account.

Ethereum USB keeps its own settings, separate from the official Ethereum app. If a transaction asks for Blind signing, turn it on in Ethereum USB’s settings on the Ledger.

## How it works

iOS has built-in support for USB smart card readers through Apple’s CryptoTokenKit framework.

Ledger’s SDK already supports the USB smart card protocol (CCID), so I enabled it in the Ethereum app and added a USB transport to Ledger Wallet on iOS.

One interesting problem was that iOS would time out while you were reviewing a transaction on the Ledger. I fixed this by having the Ledger periodically send CCID time extensions until you approve or reject it.

The changes to Ledger’s original code are available in [patches/](patches/).

# Ledger on iPhone over USB-C

Connect a Ledger Nano S Plus to a USB-C iPhone and use Ethereum in Ledger Wallet without Bluetooth.

This unofficial project builds two apps that work together. **Ledger Wallet USB** runs on your iPhone. A modified **Ethereum app** runs on your Nano S Plus. You need both. The [four patches](patches/) and [build scripts](scripts/) in this repository show what changed from Ledger’s original software.

> [!WARNING]
> This is experimental software with signing access. Use a spare device with no real funds. The modified Ethereum app replaces the official one and the Ledger will mark it as **not genuine**. Only install software you have reviewed and trust. Never share your recovery phrase.

## How to use

You need a Nano S Plus, a USB-C iPhone, a USB-C data cable and a Mac or Linux computer for the initial setup.

1. **Install the Ethereum app on the Nano S Plus.** Quit Ledger Wallet on your computer, connect the device, unlock it and leave it on the dashboard. Download the [installer](scripts/install.sh), read it, then run it and review the prompts on the device.

   ```sh
   curl -fL https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/v1.0.1/scripts/install.sh -o install.sh
   less install.sh
   bash install.sh
   ```

2. **Install Ledger Wallet USB on iPhone.** In [SideStore](https://sidestore.io), open **Sources → +**, add the following URL and install **Ledger Wallet USB (unofficial)**. It appears as **Ledger USB** on the home screen.

   ```text
   https://raw.githubusercontent.com/xavierdmello/ledger-iphone-usb/main/source.json
   ```

3. **Connect the two devices.** Plug the Nano S Plus into the iPhone, unlock it and open Ethereum on the Ledger. Open Ledger USB on the iPhone, connect over USB and add an Ethereum account. Check transaction details on the Ledger before approving.

My Ledger features such as app installation, Genuine Check and firmware updates require a computer. To undo the device change, reinstall the official Ethereum app through Ledger Wallet on desktop. Updating it also removes USB support.

## How it works

The iPhone sees the Nano S Plus as a USB smart-card reader while Ethereum is open. The wallet uses Apple’s CryptoTokenKit to talk to it. The device requests extra time while you review a transaction.

| Change | Review the code |
| --- | --- |
| Enable the smart-card interface in Ethereum | [app-ethereum](patches/app-ethereum.patch) |
| Keep the connection alive during approval | [ledger-secure-sdk](patches/ledger-secure-sdk.patch) |
| Send commands over USB from iOS | [device-sdk-ts](patches/device-sdk-ts.patch) |
| Connect, onboard and use the device in Ledger Wallet | [ledger-live](patches/ledger-live.patch) |

## Build or contribute

[Build from source](docs/building.md) using the exact revisions in [versions.json](versions.json). The scripts fetch Ledger’s code and apply the patches. You don’t need local forks.

[Download the release and checksums](https://github.com/xavierdmello/ledger-iphone-usb/releases/latest) · [Report an issue](https://github.com/xavierdmello/ledger-iphone-usb/issues)

Independent project by Xavier D’Mello. Not affiliated with Ledger. The original projects retain their respective licenses.

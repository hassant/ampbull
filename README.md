![AmpBull — a closed MacBook connected to power](docs/images/ampbull-banner.jpg)

# Keep your MacBook awake with the lid closed

**AmpBull** keeps your MacBook running while it’s plugged in, even without an external monitor. Close the lid and let a download finish, keep a long job running or stay connected from another device.

When you unplug, AmpBull lets your Mac sleep normally again. If the lid is already closed, it checks that the Mac is on battery and asks it to sleep.

**[Download for Mac](https://github.com/hassant/ampbull/releases/latest/download/AmpBull-macOS.dmg)** · [Installation guide](docs/install.md) · [Release notes and checksums](https://github.com/hassant/ampbull/releases/latest) · [Help and removal](docs/help.md)

Why I built it: [Close the Lid, Keep the Job Running](https://hassant.github.io/ampbull).

MacBook with Apple silicon or Intel · macOS 13 or newer · Administrator approval required

Open **AmpBull-macOS.dmg** in Finder and double-click **Install AmpBull**. If you already use AmpBull, [remove the old version](docs/help.md#remove-ampbull) first.

[If Gatekeeper blocks AmpBull](docs/install.md#if-gatekeeper-blocks-ampbull) · [Check the download](docs/install.md#verify-your-download) · [How it works](docs/technical.md)

**Free for personal use and use within your organisation.** You can view the source and fork it on GitHub. Selling or otherwise redistributing copies requires [prior written permission](LICENSE).

## Your first minute with AmpBull

1. **Plug in your MacBook.** Leave it on a desk with room for air to circulate.
2. **Click the bull head** at the top right of the screen. There’s no separate window to open.
3. **Look for “Keeping Mac awake”.** The checkmark beside **Automatic (AC Only)** means you’ve asked AmpBull to manage sleep. The message at the top tells you what it’s doing now.
4. **Lock your screen** with **Control + Command + Q**. Wait for the lock screen, then close the lid.

> [!IMPORTANT]
> AmpBull doesn’t lock your Mac. Never put an awake MacBook in a bag. Before packing it, choose **Allow Normal Sleep**. Keep the lid open while the menu says **Change pending**. Wait for **Sleep allowed**. This means AmpBull has released its hold, not that the Mac is already asleep.

## What the bull tells you

| Menu bar | What it means |
| --- | --- |
| **Solid bull** | AmpBull is keeping your Mac awake. |
| **Outline bull** | Click the bull to see what’s happening. Your Mac may be on battery, cooling down or waiting for a change. |

Choose **Show Power Details** for the lid and thermal state, **About AmpBull** for the version and build, or **AmpBull Help** for troubleshooting.

## Common questions

**What if the battery stops charging at 80%?** AmpBull checks whether the adapter is powering your Mac, not whether the battery is charging.

**What if my Mac gets too hot?** AmpBull stops keeping it awake when macOS reports serious or critical heat. It won’t force sleep while plugged in. Another app or your Mac’s settings could still keep it awake.

**Can I turn it off without uninstalling?** Yes. Click the bull and choose **Allow Normal Sleep**. Choose **Automatic (AC Only)** to turn it back on.

**Will plugging the charger back in wake my Mac?** Not necessarily. Open the lid if it stays asleep. Once your Mac wakes, AmpBull checks the power source and temperature again.

## Before you install

Plug in, leave the lid open and quit other sleep managers. Setup adds a background service and starts the bull menu at login. It selects **Automatic (AC Only)**. [Remove any existing copy](docs/help.md#remove-ampbull) first.

The [installation guide](docs/install.md) covers Finder, the prebuilt ZIP and building from source. Check the [release notes](CHANGELOG.md) before updating.

## Feedback and permissions

Found a confusing step or a bug? [Tell us what happened](https://github.com/hassant/ampbull/issues/new/choose). For security concerns, [report privately](SECURITY.md). You’ll need a GitHub account to send reports or permission requests.

AmpBull is **source-available**, not open source. You can build, run and privately modify it for yourself or internally at work. You can share a link to this project. To sell it or distribute it to others, including as part of another product, [request permission](https://github.com/hassant/ampbull/issues/new?template=permission.yml) first. See the [licence](LICENSE) and [contribution guide](CONTRIBUTING.md).

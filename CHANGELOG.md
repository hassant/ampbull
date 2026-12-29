# AmpBull release notes

Download the [latest published version](https://github.com/hassant/ampbull/releases/latest). See the [installation guide](docs/install.md) for the Finder, ZIP and source options.

## 1.1.0

- **Install from Finder.** Open the disk image and double-click **Install AmpBull**. The same image includes **Remove AmpBull**. Both use macOS Installer and need administrator approval.
- **Check your version.** Click the bull and choose **About AmpBull** to see the version and build. You can also run `ampbull --version`.
- **See more detail.** Turn on **Show Power Details** to see the lid and thermal state. Choose **AmpBull Help** for setup and recovery instructions.
- **Safer ZIP instructions.** The download now goes into a fresh folder. A failed download or checksum stops the installation.
- **Safer removal.** If another app owns the `ampbull` command, removal stops before closing the menu. You can still turn Automatic off.

**Updating:** Plug in and keep the lid open. Remove your existing copy before installing this version. Setup selects **Automatic (AC Only)**.

## 1.0.2

- **Install without building.** This release includes **AmpBull-macOS.zip**, built for Apple silicon and Intel Macs. Follow the [ZIP instructions](docs/install.md#install-from-the-zip) to run the same setup steps as `make install`.
- **Check your download.** Each release lists a SHA-256 checksum, and GitHub records where the download was built so you can verify it.
- **Not yet signed by Apple.** AmpBull doesn’t have an Apple Developer ID signature yet. That’s why the guide uses Terminal instead of a browser download. If you downloaded it with a browser, the installer stops before changing anything.

**Updating from 1.0.1 or earlier:** Plug in your Mac and keep the lid open. [Remove the old version](docs/help.md#remove-ampbull) from its original folder, then follow the [installation guide](docs/install.md).

## 1.0.1

- **Unplugging after a heat pause.** If the lid stays closed, AmpBull retries when it can’t read the sleep setting. If you reconnect the charger during that check, AmpBull checks again the next time you unplug. It only asks for sleep after confirming battery power and a cleared override.
- **Clearer menu messages.** The menu says **Change pending** while AmpBull is still applying a change. Before putting your Mac away, choose **Allow Normal Sleep** and wait for **Sleep allowed**.
- **Easier recovery after setup fails.** If the menu won’t start, AmpBull removes the login item it just created. If the background service was installed, keep the lid open and follow the [recovery steps](docs/help.md#installation-didnt-finish) before retrying.
- **Safer removal.** If AmpBull can’t confirm the background service has stopped, it keeps the recovery files and tells you to retry. It won’t start another copy to change the sleep setting.

**Updating from 1.0.0:** Plug in your Mac and keep the lid open. [Remove the old version](docs/help.md#remove-ampbull) from its original folder, then follow the [installation guide](docs/install.md) for the new version.

## 1.0.0

- **First release.** Keep a plugged-in MacBook awake with the lid closed, even without an external display or while charging is paused.
- **Battery and heat protection.** AmpBull releases its hold on battery power or when macOS reports serious or critical heat. It never forces sleep on external power.
- **Two ways to control sleep.** Use the bull in the menu bar or the `ampbull` command. Lock your screen yourself with Control + Command + Q before closing the lid.

[View the original source](https://github.com/hassant/ampbull/tree/c739a11bd449406a9da033f2fb8397ccad07e4e58a2a00540d6b20d1d4ee810e)

# AmpBull release notes

Download the [latest published version](https://github.com/hassant/ampbull/releases/latest). AmpBull is distributed as source code that you build on your Mac.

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

[Download 1.0.0 and read the installation instructions](https://github.com/hassant/ampbull/releases/tag/v1.0.0)

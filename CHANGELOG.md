# AmpBull release notes

Download the [latest published version](https://github.com/hassant/ampbull/releases/latest). AmpBull is distributed as source code that you build on your Mac.

## 1.0.1 (unreleased)

- **Unplugging after a heat pause.** If the lid stays closed, AmpBull rechecks the sleep setting when it can't read it straight away. Briefly reconnecting the charger during that check no longer cancels the next unplug. AmpBull only asks for sleep after confirming battery power and a cleared override.
- **Clearer menu messages.** The menu says **Change pending** while AmpBull is still applying a change. Before putting your Mac away, choose **Allow Normal Sleep** and wait for **Sleep allowed**.

## 1.0.0

- **First release.** Keep a plugged-in MacBook awake with the lid closed, even without an external display or while charging is paused.
- **Battery and heat protection.** AmpBull releases its hold on battery power or when macOS reports serious or critical heat. It never forces sleep on external power.
- **Two ways to control sleep.** Use the bull in the menu bar or the `ampbull` command. Lock your screen yourself with Control + Command + Q before closing the lid.

[Download 1.0.0 and read the installation instructions](https://github.com/hassant/ampbull/releases/tag/v1.0.0)

# AmpBull help

[Home](../README.md) · [Install](install.md) · [Technical details](technical.md)

**If you’re unsure whether the Mac can sleep, keep the lid open.** Choose **Allow Normal Sleep** from the bull menu. Check the message at the top before putting the Mac away.

## I can't find the bull

AmpBull lives in the menu bar at the top of the screen. Opening it doesn’t bring up a window or a Dock icon.

1. Move your pointer to the top of the screen. This reveals the menu bar if it’s hidden.
2. Click the desktop to switch to Finder. This can make room for more icons on a crowded menu bar.
3. Look for a small bull head near the clock. Hold the pointer over it to see **AmpBull** and the current state.
4. If it’s still missing, open **Finder → Applications → AmpBull**. If macOS says a background item was blocked, check **System Settings → General → Login Items**. Only allow the item if you recognise this installation.

## What does the message mean?

| Message | What to do |
| --- | --- |
| **Keeping Mac awake** | AmpBull is active. Lock the screen before closing the lid. |
| **Sleep allowed** | AmpBull isn’t keeping the Mac awake. This doesn’t mean the Mac is already asleep. |
| **Change pending** or **Sleep still disabled** | AmpBull hasn’t confirmed the change. Keep the lid open. If you’re packing up, choose **Allow Normal Sleep** and wait for **Sleep allowed**. If the message persists, [check the sleep settings](technical.md#verify-the-installed-state). |
| **Pausing for cooling** | AmpBull is trying to release its hold. Check again before closing the lid. |
| **Paused for cooling** | Leave the Mac open on a hard, ventilated surface. Automatic can resume when the Mac cools down. |
| **Sleep disabled elsewhere** | Another app or setting is preventing sleep. Stop that controller before using AmpBull. |
| **Unknown** or **Controls unavailable** | Keep the lid open. Sign in with the account that installed AmpBull and check the installation. |

## Automatic is checked, but the bull is an outline

The checkmark shows your choice, not whether it’s active right now. Check the message at the top. If it says **Battery**, make sure the charger or dock is actually powering the Mac. If it’s cooling down, let it cool. AmpBull won’t keep your Mac awake on battery alone.

## I want to turn it off

Choose **Allow Normal Sleep**. To remove the menu too, choose **Quit and Allow Sleep**. If the menu says **Quit AmpBull** instead, check the status first: another app may be preventing sleep.

Quitting from the installing account switches off Automatic. Reopen AmpBull from Applications and select **Automatic (AC Only)** to turn it back on. Logging out or restarting normally keeps your chosen mode.

## Installation didn’t finish

- **“No rule to make target”** usually means Terminal is in the wrong folder. Repeat [step 3](install.md#3-open-the-folder-in-terminal) with the folder containing `Makefile`.
- **“These files were downloaded with a web browser”** means `./install.sh` stopped before changing anything. Delete that copy and [download AmpBull from Terminal](install.md#download-and-install).
- **“The system service was installed”** means setup stopped after adding the background service. Keep the lid open and use the same Terminal folder.
  - If the menu **was already installed or running**, or AmpBull **couldn’t check the menu service**, don’t remove the existing menu. Follow [system-only recovery](technical.md#system-only-recovery).
  - If the new menu failed to start or activate, run `./uninstall.sh` (or `make uninstall` if you built from source). Wait for removal to finish without errors before installing again.
- **“Already installed”** before the service was added means AmpBull found an existing copy. Use the original folder to remove that copy only if it’s yours.
- **An administrator or background-service error:** keep the lid open. Don’t disable any macOS security protections. If you’re using a managed Mac, ask your IT team.

## Remove AmpBull

Don’t just drag the app to the Bin. That would leave its background service behind.

1. Open the lid. Choose **Allow Normal Sleep** if the menu is available.
2. Open Terminal. Follow [step 3 of the installation guide](install.md#3-open-the-folder-in-terminal) using the folder you kept when you installed AmpBull. If you used the download and left it in **Downloads**, type `cd ~/Downloads/AmpBull` and press **Return** instead.
3. Paste the command for how you installed, press **Return** and enter your Mac password when asked.

If you used the download:

```sh
./uninstall.sh
```

If you built from source:

```sh
make uninstall
```

This removes the menu, login item, app and background service. It also checks that AmpBull has given up its sleep setting. If Terminal tells you to retry removal, keep the lid open and leave the files in place. Wait 30 seconds, then run the same command again. If it still fails, ask an administrator to check the [recovery steps](technical.md#recovery-after-a-failed-removal).

To update, remove the old version first and [install the new one](install.md).

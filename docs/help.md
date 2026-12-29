# AmpBull help

[Home](../README.md) · [Install](install.md) · [Technical details](technical.md)

**If you’re unsure whether the Mac can sleep, keep the lid open.** Choose **Allow Normal Sleep** from the bull menu. Check the message at the top before putting the Mac away.

## I can't find the bull

AmpBull lives in the menu bar at the top of the screen. Opening it doesn’t bring up a window or a Dock icon.

1. Move your pointer to the top of the screen. This reveals the menu bar if it’s hidden.
2. Click the desktop to switch to Finder. This can make room for more icons on a crowded menu bar.
3. Look for a small bull head near the clock. Hold the pointer over it to see **AmpBull** and the current state.
4. If it’s still missing, open **Finder → Applications → AmpBull**. If macOS says a background item was blocked, check **System Settings → General → Login Items**. Only allow the item if you recognise this installation.

## Check the version or power details

In AmpBull 1.1 or later, click the bull near the clock and choose:

- **About AmpBull** to see the installed version and build. In Terminal, `ampbull --version` prints the same numbers.
- **Show Power Details** to add the lid position and the thermal state reported by macOS. Choose it again to hide them. AmpBull remembers this choice for your account. The thermal guard stays on either way.
- **AmpBull Help** to open this guide in your browser.

In earlier releases, select **AmpBull** in Applications and press **Command + I** to see the version.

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

- **Installer reported a failure.** Keep the lid open. In Installer, choose **Window → Installer Log**, select **Show All Logs** and look for the last message from AmpBull. Don’t post the full log.
- **Gatekeeper blocked the package or app.** Follow the [steps for the item named by macOS](install.md#if-gatekeeper-blocks-ampbull). Stop if the warning reports malware or damage.
- **The ZIP checksum failed, files are missing or the download is quarantined.** Stop before entering a password. Leave the original files and macOS security settings intact. Check the [official release](https://github.com/hassant/ampbull/releases/latest) and ask IT on a managed Mac.
- **“No rule to make target”** usually means Terminal is in the wrong folder. Repeat [step 3](install.md#3-open-the-folder-in-terminal) with the folder containing `Makefile`.
- **“The system service was installed”** means setup stopped after adding the background service. Keep the lid open.
  - If the menu **was already installed or running**, or AmpBull **couldn’t check the menu service**, don’t remove the existing menu. Follow [system-only recovery](technical.md#system-only-recovery).
  - If the new menu failed to start or activate, follow [Remove AmpBull](#remove-ampbull). Wait for removal to finish without errors before installing again.
- **“Already installed”** before the service was added means AmpBull found an existing copy. Remove that copy only if it’s yours.
- **An administrator or background-service error:** keep the lid open. Don’t disable any macOS security protections. If you’re using a managed Mac, ask your IT team.

## Remove AmpBull

Don’t just drag the app to the Bin. That would leave its background service behind.

Sign in to the account that installed AmpBull. Plug in and keep the lid open. If you see the bull, choose **Allow Normal Sleep**, wait for **Sleep allowed**, then quit AmpBull.

### From Finder

1. Open **AmpBull-macOS.dmg**. If you no longer have the image, get it from the [official release](https://github.com/hassant/ampbull/releases/latest).
2. Double-click **Remove AmpBull.pkg**. If [Gatekeeper blocks it](install.md#if-gatekeeper-blocks-ampbull), check the message for the removal package. Read the introduction. The **Install** button in macOS Installer runs the removal tool.
3. Approve removal and wait for Installer to finish. Eject the disk image.

### From Terminal

For ZIP and source installations, [open the original folder in Terminal](install.md#3-open-the-folder-in-terminal). Use the folder containing `uninstall.sh` for the ZIP or `Makefile` for source. Run the matching command and enter your Mac password when asked.

If you used the ZIP:

```sh
./uninstall.sh
```

If you built from source:

```sh
make uninstall
```

### If removal stops

If AmpBull says **The CLI link belongs to another app**, leave that file in place. If the menu is running, it stays available. Choose **Allow Normal Sleep** and ask an administrator to check `/usr/local/bin/ampbull` before retrying.

Removal checks that AmpBull has released its sleep setting. If you see an error, keep the lid open and leave the files in place. Wait 30 seconds, then retry removal. If it still fails, ask an administrator to check the [recovery steps](technical.md#recovery-after-a-failed-removal).

To update, finish removing the old version before you [install the new one](install.md). A new installation starts in **Automatic (AC Only)**.

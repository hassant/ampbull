# Install AmpBull

[Home](../README.md) · [Help and removal](help.md)

You’ll use Terminal once to set up AmpBull. After that, you can control it from the bull icon at the top of your screen.

## Before you start

- Choose **Apple menu → About This Mac**. You need a MacBook running macOS 13 (Ventura) or newer.
- You’ll need permission to install software as an administrator. On a work Mac, check with your IT team first.
- Plug in, keep the lid open and quit other apps that prevent sleep. Remove their background services too. Don’t run two sleep managers together.
- Already have AmpBull? [Remove your existing copy](help.md#remove-ampbull) before installing a new version.

## 1. Get the files

1. Open the [latest AmpBull release](https://github.com/hassant/ampbull/releases/latest) on your Mac.
2. Under **Assets**, click **Source code (zip)**. The ZIP contains AmpBull’s source files. There’s no prebuilt app or disk image in this release.
3. Open **Finder → Downloads**. If you see a ZIP file, double-click it to unpack it. If your browser already unpacked it, look for a folder named `ampbull-` followed by the version number.
4. Open the unpacked folder. Check that it contains **Makefile**, **Sources** and **Scripts**. Keep this folder somewhere private on this Mac, not in a shared or synced folder. You’ll need it to uninstall.

Only use files from the [official project](https://github.com/hassant/ampbull). The installer asks for permission to add a background service that can change your Mac’s sleep setting. For personal and workplace use, see the [licence](../LICENSE).

## 2. Get Apple’s free tools

Press **Command + Space**, type **Terminal** and press **Return**. Paste this line and press **Return**:

```sh
xcode-select --install
```

If a window opens, choose **Install** and wait for it to finish. If Terminal says the tools are already installed, continue. You don’t need a paid Apple developer account.

## 3. Open the folder in Terminal

1. Type `cd` followed by **one space**. Don’t press Return yet.
2. Drag the unpacked **folder** from Finder onto the Terminal window. This fills in its location for you.
3. Press **Return**.

## 4. Install

Paste this line and press **Return**:

```sh
make install
```

AmpBull builds and checks itself first. You’ll see lines of text scroll past. When Terminal asks for **Password**, type your Mac login password and press **Return**. Nothing appears while you type, not even dots. That’s normal.

The installer adds AmpBull to **Applications**, starts its background service and puts the menu in your login items. It selects **Automatic (AC Only)** after both parts start. If you see an error, leave the lid open and [check the recovery steps](help.md#installation-didnt-finish) before trying again.

## 5. Check that it worked

Look for the **bull head** near the clock. Click it. With the charger connected and the Mac at a normal temperature, you should see **Keeping Mac awake** and **AC power**.

You can close Terminal now. Before you close the lid, press **Control + Command + Q** and wait for the lock screen. Keep the Mac on a hard, ventilated surface.

[Using AmpBull](../README.md#your-first-minute-with-ampbull) · [I can’t find the bull](help.md#i-cant-find-the-bull)

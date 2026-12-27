# Install AmpBull

[Home](../README.md) · [Help and removal](help.md)

You’ll use Terminal once to set up AmpBull. After that, you can control it from the bull icon at the top of your screen.

There are two ways to install it. Most people should [download the ready-made copy](#download-and-install). You can also [build it from source](#build-from-source) with Apple’s free developer tools.

## Before you start

- Choose **Apple menu → About This Mac**. You need a MacBook running macOS 13 (Ventura) or newer, with Apple silicon or Intel.
- You’ll need permission to install software as an administrator. On a work Mac, check with your IT team first.
- Plug in, keep the lid open and quit other apps that prevent sleep. Remove their background services too. Don’t run two sleep managers together.
- Already have AmpBull? [Remove your existing copy](help.md#remove-ampbull) before installing a new version.

## Download and install

### 1. Open Terminal

Press **Command + Space**, type **Terminal** and press **Return**.

### 2. Download and check AmpBull

Paste these lines and press **Return**:

```sh
cd ~/Downloads
curl -fLO https://github.com/hassant/ampbull/releases/latest/download/AmpBull-macOS.zip
curl -fLO https://github.com/hassant/ampbull/releases/latest/download/SHA256SUMS
shasum -a 256 -c SHA256SUMS
```

The last line should say **AmpBull-macOS.zip: OK**. If it says **FAILED**, stop. Delete both files and try again later.

### 3. Install

Paste this line and press **Return**:

```sh
ditto -x -k AmpBull-macOS.zip . && cd AmpBull && ./install.sh
```

When Terminal asks for **Password**, type your Mac login password and press **Return**. Nothing appears while you type, not even dots. That’s normal.

The installer adds AmpBull to **Applications**, starts its background service and puts the menu in your login items. It selects **Automatic (AC Only)** after both parts start. If you see an error, leave the lid open and [check the recovery steps](help.md#installation-didnt-finish) before trying again.

Keep the **AmpBull** folder in **Downloads**, or move it somewhere private on this Mac. You’ll need it to remove AmpBull. Then [check that it worked](#check-that-it-worked).

### Why Terminal and not a browser download?

AmpBull isn’t signed with an Apple Developer ID yet. When a browser downloads a file, macOS marks it as coming from the internet. macOS can then block unsigned software, including AmpBull’s background service. Files that `curl` downloads in Terminal don’t get that mark. The checksum in step 2 is how you know the download is the one GitHub built.

If you downloaded the ZIP with a browser, `./install.sh` stops before changing anything. Delete that copy and use the steps above. Don’t turn off macOS security features to install AmpBull.

If macOS still says AmpBull can’t be opened, and you downloaded it from this project with a passing checksum, you can allow it once. Choose **Apple menu → System Settings → Privacy & Security**, scroll to **Security** and click **Open Anyway**. The button only appears for about an hour after macOS blocks the app. See Apple’s guide to [opening an app from an unknown developer](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unidentified-developer-mh40616/mac).

### Optional: check where the download was built

GitHub records which workflow built each download. If you have the [GitHub CLI](https://cli.github.com), run this in the same folder:

```sh
gh attestation verify AmpBull-macOS.zip --repo hassant/ampbull
```

## Build from source

Use this if you’d rather compile AmpBull yourself. You don’t need a paid Apple developer account.

### 1. Get the files

1. Open the [latest AmpBull release](https://github.com/hassant/ampbull/releases/latest) on your Mac.
2. Under **Assets**, click **Source code (zip)**.
3. Open **Finder → Downloads**. If you see a ZIP file, double-click it to unpack it. If your browser already unpacked it, look for a folder named `ampbull-` followed by the version number.
4. Open the unpacked folder. Check that it contains **Makefile**, **Sources** and **Scripts**. Keep this folder somewhere private on this Mac, not in a shared or synced folder. You’ll need it to uninstall.

Only use files from the [official project](https://github.com/hassant/ampbull). The installer asks for permission to add a background service that can change your Mac’s sleep setting. For personal and workplace use, see the [licence](../LICENSE).

### 2. Get Apple’s free tools

Open Terminal. Paste this line and press **Return**:

```sh
xcode-select --install
```

If a window opens, choose **Install** and wait for it to finish. If Terminal says the tools are already installed, continue.

### 3. Open the folder in Terminal

1. Type `cd` followed by **one space**. Don’t press Return yet.
2. Drag the unpacked **folder** from Finder onto the Terminal window. This fills in its location for you.
3. Press **Return**.

### 4. Build and install

Paste this line and press **Return**:

```sh
make install
```

AmpBull builds and checks itself first. You’ll see lines of text scroll past. When Terminal asks for **Password**, type your Mac login password and press **Return**. The rest works the same as the [download](#3-install).

## Check that it worked

Look for the **bull head** near the clock. Click it. With the charger connected and the Mac at a normal temperature, you should see **Keeping Mac awake** and **AC power**.

You can close Terminal now. Before you close the lid, press **Control + Command + Q** and wait for the lock screen. Keep the Mac on a hard, ventilated surface.

[Using AmpBull](../README.md#your-first-minute-with-ampbull) · [I can’t find the bull](help.md#i-cant-find-the-bull)

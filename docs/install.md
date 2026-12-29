# Install AmpBull

[Home](../README.md) · [Help and removal](help.md)

Use [Finder](#download-and-install) for the simplest setup. You can also [install the ZIP](#install-from-the-zip) or [build from source](#build-from-source).

## Before you start

- Choose **Apple menu → About This Mac**. You need a MacBook running macOS 13 (Ventura) or newer, with Apple silicon or Intel.
- You’ll need permission to install software as an administrator. On a work Mac, check with your IT team first.
- Plug in, keep the lid open and quit other apps that prevent sleep. Remove their background services too. Don’t run two sleep managers together.
- Already have AmpBull? [Remove your existing copy](help.md#remove-ampbull) before installing a new version.

## Download and install

1. Open the [latest release](https://github.com/hassant/ampbull/releases/latest). Under **Assets**, download **AmpBull-macOS.dmg**. The same file works on Apple silicon and Intel.
2. Read the [security guidance](#verify-your-download). Open the disk image in Finder and double-click **Install AmpBull.pkg**. Finder may hide the `.pkg` extension. [If Gatekeeper blocks AmpBull](#if-gatekeeper-blocks-ampbull), check which item macOS named.
3. Read the introduction and follow macOS Installer. Approve the administrator request only if you trust the download. AmpBull adds an app to **Applications**, a system power service and a login item for your account.
4. Click the bull near the clock and [check that it worked](#check-that-it-worked). You can eject the disk image. Keep it or download it again to [remove AmpBull](help.md#remove-ampbull).

Setup selects **Automatic (AC Only)** after the service and menu start. If Installer reports a failure, leave the lid open and [check the recovery steps](help.md#installation-didnt-finish).

## Verify your download

**AmpBull has no Developer ID signature or Apple notarisation.** The disk image and Installer packages are unsigned. The app and service have ad hoc signatures for integrity. Only grant administrator access if you trust the source.

Only use [official releases](https://github.com/hassant/ampbull/releases). Finder setup needs no Terminal commands. For an additional check, compare the SHA-256 value on the release page with the file you downloaded. If it’s in **Downloads**, open Terminal and run:

```sh
shasum -a 256 "$HOME/Downloads/AmpBull-macOS.dmg"
```

If the values differ, stop. A match means your copy agrees with the release. It cannot identify the developer or prove that a program is safe.

To check which GitHub workflow built a file, you can also use the [GitHub CLI](https://cli.github.com) before opening the file:

```sh
gh attestation verify "$HOME/Downloads/AmpBull-macOS.dmg" --repo hassant/ampbull
```

## If Gatekeeper blocks AmpBull

Use these steps only for a developer identity warning on a Mac where you can approve software. First [check the disk image](#verify-your-download) against the checksum for the same release. **Stop** if the checksum differs, macOS reports damage or malware, or your organisation blocks the software. On a managed Mac, ask IT.

1. In Finder, try to open the item you need. For setup, that’s **Install AmpBull.pkg** inside the disk image. For removal, it’s **Remove AmpBull.pkg**. If macOS names **AmpBull.app**, open it from **Applications**.
2. Dismiss the warning. Choose **Apple menu → System Settings → Privacy & Security** and scroll to **Security**.
3. Find the message naming that exact item. Choose **Open Anyway**. Some versions show **Open** first. Confirm the item’s name again and authenticate if macOS asks.
4. Continue in Installer or return to the bull menu. If the power service fails to start, keep the lid open and [check the Installer log](help.md#installation-didnt-finish).

Apple shows this option for about an hour after the blocked attempt. If it’s missing, try opening the same item once more. If it’s still missing, stop. Leave Gatekeeper enabled. See [Apple’s guide to opening a specific app](https://support.apple.com/en-au/guide/mac-help/mh40616/mac) and [Apple’s explanation of security alerts](https://support.apple.com/en-us/102445).

**Optional Terminal check:** To see whether your browser marked the disk image as downloaded, run:

```sh
xattr -p com.apple.quarantine "$HOME/Downloads/AmpBull-macOS.dmg"
```

This only reads the download marker. `No such xattr` means the marker is absent. Neither result establishes trust. Leave the marker intact. The ZIP installer’s quarantine check is separate from Finder’s approval prompt.

## Install from the ZIP

This option uses Terminal and needs no developer tools. Read [the security guidance](#verify-your-download) first. The commands download the latest ZIP and checksums into a new folder in **Downloads**. They check only the ZIP and stop on any error.

Press **Command + Space**, type **Terminal** and press **Return**. Paste the entire block together:

```sh
(
  set -e -o pipefail
  folder=$(mktemp -d "$HOME/Downloads/AmpBull.XXXXXXXX")
  cd "$folder"
  base=https://github.com/hassant/ampbull/releases/latest/download
  curl -q -fsSLO --proto '=https' "$base/AmpBull-macOS.zip"
  curl -q -fsSLO --proto '=https' "$base/SHA256SUMS"
  grep -E '^[0-9a-f]{64}  AmpBull-macOS\.zip$' SHA256SUMS | shasum -a 256 -c -
  ditto -x -k AmpBull-macOS.zip .
  ./AmpBull/install.sh
)
```

For an optional provenance check, insert `gh attestation verify AmpBull-macOS.zip --repo hassant/ampbull` immediately before the `ditto` line.

Look for **AmpBull-macOS.zip: OK** before the password prompt. Type your Mac login password and press **Return**. Nothing appears while you type. Keep the extracted **AmpBull** folder with `uninstall.sh` for removal. [Check the bull menu](#check-that-it-worked).

If the check fails or the installer reports quarantined files, stop. Don’t remove security attributes. See [installation help](help.md#installation-didnt-finish).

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

AmpBull builds and checks itself first. When Terminal asks for **Password**, type your Mac login password and press **Return**. Setup adds the system service and menu, then selects **Automatic (AC Only)**.

## Check that it worked

Look for the **bull head** near the clock. Click it. With the charger connected and the Mac at a normal temperature, you should see **Keeping Mac awake** and **AC power**.

From 1.1, choose **About AmpBull** to confirm the version and build. **Show Power Details** adds the lid and thermal state to the menu. Before closing the lid, press **Control + Command + Q** and wait for the lock screen. Keep the Mac on a hard, ventilated surface.

[Using AmpBull](../README.md#your-first-minute-with-ampbull) · [I can’t find the bull](help.md#i-cant-find-the-bull)

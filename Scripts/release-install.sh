#!/bin/bash
# Install the prebuilt AmpBull download. Runs the same steps as `make install` without building.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
fail() { echo "AmpBull: $*" >&2; exit 1; }
cd "$(dirname "$0")"
[[ $EUID != 0 ]] || fail 'Run ./install.sh as yourself, without sudo. It asks for your password when it needs it.'
[[ -d .build/AmpBull.app && -f .build/ampbulld && -f Scripts/system.sh && -f Scripts/menu.sh ]] ||
    fail 'Run this from the unpacked AmpBull folder.'

minimum=$(plutil -extract LSMinimumSystemVersion raw -o - .build/AmpBull.app/Contents/Info.plist)
current=$(sw_vers -productVersion)
(( ${current%%.*} >= ${minimum%%.*} )) || fail "AmpBull needs macOS $minimum or newer. This Mac has macOS $current."

# Browsers mark downloads as quarantined. Without a Developer ID signature, macOS may then
# block the background service after it is installed, so stop before anything changes.
attributes=$(xattr -r -l . 2>/dev/null || true)
if [[ $attributes == *com.apple.quarantine* ]]; then
    fail 'These files were downloaded with a web browser. Nothing was installed.
Delete this folder and the ZIP, then use the Terminal commands in the install guide:
https://github.com/hassant/ampbull/blob/main/docs/install.md'
fi

/bin/bash Scripts/menu.sh preflight
echo 'AmpBull: Enter your Mac login password to add the background service. Nothing appears while you type.'
sudo /bin/bash Scripts/system.sh install "$(id -u)"
/bin/bash Scripts/menu.sh install || {
    echo 'AmpBull: The system service was installed. Keep the lid open and follow the recovery steps in docs/help.md before retrying.' >&2
    exit 1
}
echo 'AmpBull is installed. Look for the bull head near the clock. Keep this folder to remove AmpBull later.'

#!/bin/bash
# Check the prebuilt files before handing setup to the system and menu scripts.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
fail() { echo "AmpBull: $*" >&2; exit 1; }
cd "$(dirname "$0")/.."
[[ -s Scripts/system.sh && -s Scripts/menu.sh && -s Resources/com.hassant.ampbull.menu.plist ]] ||
    fail 'The download is incomplete. Nothing was changed.'

# Browsers mark downloads as quarantined. Without a Developer ID signature, macOS may then
# block the background service after it is installed, so stop before anything changes.
attributes=$(xattr -rs .) || fail 'Could not check all downloaded files. Nothing was changed.'
[[ $attributes != *com.apple.quarantine* ]] ||
    fail 'macOS marked these files as quarantined. Nothing was changed. See the installation guide.'

[[ ${1:-} != uninstall ]] || exit 0
[[ ${1:-} == install ]] || fail 'Expected install or uninstall.'
contents=.build/AmpBull.app/Contents
[[ -x $contents/MacOS/AmpBull && -x .build/ampbulld && -s Resources/com.hassant.ampbull.powerd.plist &&
   -s $contents/Info.plist && -s $contents/Resources/AmpBull.icns && -s $contents/_CodeSignature/CodeResources ]] ||
    fail 'The download is incomplete. Nothing was installed.'
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - "$contents/Info.plist")
current=$(sw_vers -productVersion)
[[ $minimum =~ ^[1-9][0-9]*\.0$ && $current =~ ^[1-9][0-9]*(\.[0-9]+)*$ ]] || fail 'Cannot verify the macOS version.'
(( ${current%%.*} >= ${minimum%%.*} )) || fail "AmpBull needs macOS $minimum or newer. This Mac has macOS $current."
codesign --verify --strict --all-architectures .build/AmpBull.app .build/ampbulld ||
    fail 'The app or service failed its integrity check. Nothing was installed.'

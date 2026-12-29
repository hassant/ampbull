#!/bin/bash
# Use the same checked files as the ZIP. Installer authorises the existing service setup.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$1
minimum=$2
work=$(mktemp -d "$PWD/.build/dmg.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/image"

package() {
    local action=$1 title=$2 name=$3 id=com.hassant.ampbull.$1 root=$work/$1
    mkdir -p "$root/files" "$root/resources"
    install -m 755 Scripts/pkg-postinstall.sh "$root/files/postinstall"
    printf '%s\n' "$action" > "$root/files/action"
    ditto dist/AmpBull/Scripts "$root/files/Scripts"
    ditto dist/AmpBull/Resources "$root/files/Resources"
    if [[ $action == install ]]; then
        ditto dist/AmpBull/.build "$root/files/.build"
    fi
    cat > "$root/resources/Welcome.txt"
    pkgbuild --nopayload --scripts "$root/files" --identifier "$id" --version "$version" "$root/component.pkg"
    cat > "$root/Distribution.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<installer-gui-script minSpecVersion="2">
    <title>$title</title>
    <welcome file="Welcome.txt" mime-type="text/plain"/>
    <options customize="never" require-scripts="false" hostArchitectures="arm64,x86_64"/>
    <domains enable_anywhere="false" enable_currentUserHome="false" enable_localSystem="true"/>
    <volume-check><allowed-os-versions><os-version min="$minimum"/></allowed-os-versions></volume-check>
    <choices-outline><line choice="default"/></choices-outline>
    <choice id="default" visible="false"><pkg-ref id="$id"/></choice>
    <pkg-ref id="$id" version="$version">component.pkg</pkg-ref>
</installer-gui-script>
XML
    productbuild --distribution "$root/Distribution.xml" --resources "$root/resources" \
        --package-path "$root" "$work/image/$name.pkg"
}

package install "AmpBull $version" 'Install AmpBull' <<TEXT
Keep your MacBook plugged in with the lid open. Quit other sleep managers and remove any previous copy of AmpBull first.

Installer needs administrator approval to add AmpBull to Applications, install the power service and start the menu at login. Setup selects Automatic (AC Only).

When setup finishes, click the bull near the clock. Check for "Keeping Mac awake". Lock with Control-Command-Q before closing the lid.

If setup fails, keep the lid open. Choose Window > Installer Log and look for AmpBull.
TEXT

package uninstall 'AmpBull Removal' 'Remove AmpBull' <<TEXT
Continue only if you want to remove AmpBull. Keep the lid open. Choose Allow Normal Sleep and quit AmpBull first if the menu is available.

The Install button runs the removal tool. With administrator approval, it removes the menu, login item, app, command and power service. It checks that AmpBull has released its sleep setting.

If removal fails, leave the files in place. Keep the lid open and see the recovery steps in AmpBull Help.
TEXT

hdiutil create -quiet -volname "AmpBull $version" -fs HFS+ -format UDZO -srcfolder "$work/image" dist/AmpBull-macOS.dmg

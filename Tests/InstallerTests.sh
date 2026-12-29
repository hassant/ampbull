#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID != 0 ]] || exit 1
source Scripts/pkg-postinstall.sh
fixture=$(mktemp -d "$PWD/.build/installer-tests.XXXXXXXX")
trap 'rm -rf "$fixture"' EXIT

# Run the documented ZIP check with local files only. Stop at the extraction boundary.
mkdir -p "$fixture/Downloads"
cat > "$fixture/recipe" <<'SH'
curl() {
    case $* in
        */AmpBull-macOS.zip) cp "$HOME/AmpBull-macOS.zip" . ;;
        */SHA256SUMS) cp "$HOME/SHA256SUMS" . ;;
        *) return 1 ;;
    esac
}
SH
awk '/^## Install from the ZIP$/ { zip=1 }
     zip && /^```sh$/ { code=1; next }
     code && /^  ditto / { print "  touch \"$HOME/extracted\"\n)"; exit }
     code && /^```/ { exit 1 }
     code { print }' docs/install.md >> "$fixture/recipe"
(
    cd "$fixture"
    export HOME=$fixture
    echo fixture > AmpBull-macOS.zip
    echo image > AmpBull-macOS.dmg
    for interpreter in /bin/bash /bin/zsh; do
        shasum -a 256 AmpBull-macOS.dmg AmpBull-macOS.zip > SHA256SUMS
        "$interpreter" "$fixture/recipe" >/dev/null
        rm extracted
        echo changed >> AmpBull-macOS.zip
        if "$interpreter" "$fixture/recipe" >/dev/null 2>&1 || [[ -e extracted ]]; then exit 1; fi
        shasum -a 256 AmpBull-macOS.dmg > SHA256SUMS
        if "$interpreter" "$fixture/recipe" >/dev/null 2>&1 || [[ -e extracted ]]; then exit 1; fi
        rm SHA256SUMS
        if "$interpreter" "$fixture/recipe" >/dev/null 2>&1 || [[ -e extracted ]]; then exit 1; fi
    done
)
echo 'PASS ZIP instructions stop before extraction on a failed download or checksum'

root="$fixture/AmpBull setup"
mkdir -p "$root/Scripts" "$root/Resources" "$root/.build"
cp Scripts/release-install.sh "$root/install.sh"
cp Scripts/release-uninstall.sh "$root/uninstall.sh"
cp Scripts/check-download.sh "$root/Scripts/"
cp Resources/com.hassant.ampbull.*.plist "$root/Resources/"
ditto .build/AmpBull.app "$root/.build/AmpBull.app"
cp .build/ampbulld "$root/.build/"

# Only the fixture contains these stand-ins. Neither sudo nor the real service scripts run.
cd "$root"
echo 'exit 70' > Scripts/menu.sh
cat > Scripts/system.sh <<'SH'
echo "system $1" >> "$events"
[[ $2 == "$EUID" && $failure != "system $1" ]]
SH
check() { /bin/bash Scripts/check-download.sh "$1"; }
refuse() {
    if "$@" > "$fixture/error" 2>&1; then fail "Unexpectedly accepted $*"; fi
    grep -q 'AmpBull:' "$fixture/error"
}
check install
check uninstall
refuse check invalid
for file in .build/ampbulld .build/AmpBull.app/Contents/{Info.plist,Resources/AmpBull.icns,_CodeSignature/CodeResources}; do
    mv "$file" "$fixture/saved"
    refuse /bin/bash install.sh
    grep -q incomplete "$fixture/error"
    check uninstall
    mv "$fixture/saved" "$file"
done
info=.build/AmpBull.app/Contents/Info.plist
cp "$info" "$fixture/original.plist"
plutil -replace LSMinimumSystemVersion -string 999.0 "$info"
refuse /bin/bash install.sh
grep -q 'needs macOS' "$fixture/error"
cp "$fixture/original.plist" "$info"
plutil -replace CFBundleVersion -string 999 "$info"
refuse /bin/bash install.sh
grep -q 'integrity check' "$fixture/error"
cp "$fixture/original.plist" "$info"
refuse /bin/bash -c 'xattr() { return 1; }; source "$0" install' Scripts/check-download.sh
grep -q 'Could not check' "$fixture/error"
touch Resources/browser-file
xattr -w com.apple.quarantine '0083;00000000;AmpBullTest;' Resources/browser-file
refuse /bin/bash install.sh
grep -q quarantined "$fixture/error"
refuse /bin/bash uninstall.sh
grep -q quarantined "$fixture/error"
rm Resources/browser-file
check install
echo 'PASS download checks for incomplete, unsupported, unreadable and quarantined files'

account=$EUID
menu_root=$root
export events=$fixture/events failure
launchctl() {
    [[ $PWD == / && -z ${TMPDIR:-} && $# == 11 && ${10} == "$menu_root/Scripts/menu.sh" ]] || return 2
    [[ $* == "asuser $account /usr/bin/sudo -n -H -u #$account -- /bin/bash $menu_root/Scripts/menu.sh ${11}" ]] || return 2
    echo "menu ${11}" >> "$events"
    if [[ $failure == uncertain && -f $fixture/started ]]; then return 1; fi
    if [[ ${11} == install ]]; then touch "$fixture/started"; fi
    [[ $failure != "menu ${11}" && ! ( $failure == uncertain && ${11} == install ) ]]
}
scenario() {
    local status=0
    failure=$2
    : > "$events"
    rm -f "$fixture/started"
    (run_package "$1") 2> "$fixture/error" || status=$?
    [[ $status == "$3" && $(paste -sd ',' "$events") == "$4" ]] || fail "Unexpected $1 sequence: $failure"
}
scenario install none 0 'menu preflight,system install,menu install'
scenario install 'menu preflight' 1 'menu preflight'
scenario install 'system install' 1 'menu preflight,system install'
scenario install 'menu install' 1 'menu preflight,system install,menu install,menu preflight,system uninstall'
scenario install uncertain 1 'menu preflight,system install,menu install,menu preflight'
scenario uninstall none 0 'menu uninstall,system uninstall'
scenario uninstall 'menu uninstall' 1 'menu uninstall'
scenario uninstall 'system uninstall' 1 'menu uninstall,system uninstall'
scenario invalid none 1 ''
echo 'PASS Finder setup, console-user handoff, guarded rollback and removal order'

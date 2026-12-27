#!/bin/bash
# Build, test and stage the prebuilt download in dist/. Installs nothing and changes no settings.
set -Eeuo pipefail
export LC_ALL=C
fail() { echo "AmpBull: $*" >&2; exit 1; }
cd "$(dirname "$0")/.."
[[ $EUID != 0 ]] || fail 'Package as a normal user.'

version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - Resources/Info.plist)
tag=${RELEASE_TAG:-}
if [[ -n $tag ]]; then
    [[ $tag == "v$version" ]] || fail "Tag $tag does not match version $version in Resources/Info.plist."
    grep -qx "## $version" CHANGELOG.md || fail "Remove the unreleased marker from the $version release notes before tagging."
fi

# Test the native build first, then rebuild the shipped executables for Apple silicon and Intel.
rm -rf .build dist
make check
rm -rf .build
make build ARCHS='arm64 x86_64'

check_signatures() {
    codesign --verify --strict -R='identifier "com.hassant.ampbull"' "$1/AmpBull.app"
    codesign --verify --strict -R='identifier "com.hassant.ampbull.powerd"' "$1/ampbulld"
}
app=.build/AmpBull.app
for executable in "$app/Contents/MacOS/AmpBull" .build/ampbulld; do
    lipo "$executable" -verify_arch arm64 x86_64 || fail "$executable is not a universal build."
    [[ $(xcrun vtool -show-build "$executable" | awk '$1 == "minos" {print $2}' | sort -u) == "$minimum" ]] ||
        fail "$executable does not target macOS $minimum."
done
check_signatures .build
[[ $("$app/Contents/MacOS/AmpBull" --help) == 'Usage: ampbull [status|auto|off]' ]]

# Same layout as a source checkout after `make build`, so the tested install scripts run unchanged.
stage=dist/AmpBull
mkdir -p "$stage/.build" "$stage/Scripts" "$stage/Resources" "$stage/docs"
ditto "$app" "$stage/.build/AmpBull.app"
ditto .build/ampbulld "$stage/.build/ampbulld"
install -m 755 Scripts/system.sh Scripts/menu.sh "$stage/Scripts/"
install -m 644 Resources/com.hassant.ampbull.menu.plist Resources/com.hassant.ampbull.powerd.plist "$stage/Resources/"
install -m 755 Scripts/release-install.sh "$stage/install.sh"
install -m 755 Scripts/release-uninstall.sh "$stage/uninstall.sh"
install -m 644 LICENSE CHANGELOG.md "$stage/"
install -m 644 docs/install.md docs/help.md docs/technical.md "$stage/docs/"
cat > "$stage/README.txt" <<TEXT
AmpBull $version

Install: open Terminal in this folder and run ./install.sh
Remove:  open Terminal in this folder and run ./uninstall.sh

Keep this folder. You need it to remove AmpBull later.
Guide: https://github.com/hassant/ampbull/blob/v$version/docs/install.md
TEXT
check_signatures "$stage/.build"

# ditto keeps permissions and code signatures intact inside the ZIP.
(cd dist && ditto -c -k --keepParent AmpBull AmpBull-macOS.zip && shasum -a 256 AmpBull-macOS.zip > SHA256SUMS)

ref=${tag:-main}
{
    awk -v version="$version" '/^## / { current = ($2 == version); next } current' CHANGELOG.md
    cat <<NOTES

## Install

You need a MacBook with macOS $minimum or newer and an administrator password. You don't need Apple's developer tools. Open Terminal and paste:

\`\`\`sh
cd ~/Downloads
curl -fLO https://github.com/hassant/ampbull/releases/download/v$version/AmpBull-macOS.zip
curl -fLO https://github.com/hassant/ampbull/releases/download/v$version/SHA256SUMS
shasum -a 256 -c SHA256SUMS
ditto -x -k AmpBull-macOS.zip . && cd AmpBull && ./install.sh
\`\`\`

AmpBull isn't signed with an Apple Developer ID yet. See the [installation guide](https://github.com/hassant/ampbull/blob/$ref/docs/install.md) for why you install it from Terminal, how to check the download and how to build from source instead. To remove it, follow [Remove AmpBull](https://github.com/hassant/ampbull/blob/$ref/docs/help.md#remove-ampbull).
NOTES
} > dist/release-notes.md
echo "PASS packaged AmpBull $version for Apple silicon and Intel in dist/"

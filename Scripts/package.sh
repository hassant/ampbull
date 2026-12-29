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
download=AmpBull-macOS.dmg
if [[ -n $tag ]]; then
    [[ $tag == "v$version" ]] || fail "Tag $tag does not match version $version in Resources/Info.plist."
    grep -Fxq "## $version" CHANGELOG.md || fail "Remove the unreleased marker from the $version release notes before tagging."
    download="https://github.com/hassant/ampbull/releases/download/$tag/$download"
fi
ref=${tag:-main}

# Test the native build first, then rebuild the shipped executables for Apple silicon and Intel.
[[ ! -L .build && ! -L dist ]] || fail 'Use local build and distribution directories.'
rm -rf .build/AmpBull.app .build/AmpBull.iconset .build/ampbulld dist/AmpBull
rm -f dist/AmpBull-macOS.{dmg,zip} dist/SHA256SUMS dist/release-notes.md
make check
make build ARCHS='arm64 x86_64'

check_signatures() {
    codesign --verify --strict --all-architectures -R='identifier "com.hassant.ampbull"' "$1/AmpBull.app"
    codesign --verify --strict --all-architectures -R='identifier "com.hassant.ampbull.powerd"' "$1/ampbulld"
}
app=.build/AmpBull.app
for executable in "$app/Contents/MacOS/AmpBull" .build/ampbulld; do
    for arch in arm64 x86_64; do
        lipo "$executable" -verify_arch "$arch" || fail "$executable is missing $arch."
        [[ $(xcrun vtool -arch "$arch" -show-build "$executable" | awk '$1 == "minos" {print $2}') == "$minimum" ]] ||
            fail "$executable ($arch) does not target macOS $minimum."
    done
done
check_signatures .build
build=$(plutil -extract CFBundleVersion raw -o - Resources/Info.plist)
reported=$("$app/Contents/MacOS/AmpBull" --version)
[[ $reported == "AmpBull $version ($build)" ]] || fail "Unexpected app version: $reported"

# Same layout as a source checkout after `make build`, so the tested install scripts run unchanged.
stage=dist/AmpBull
mkdir -p "$stage/.build" "$stage/Scripts" "$stage/Resources" "$stage/docs/images"
ditto "$app" "$stage/.build/AmpBull.app"
ditto .build/ampbulld "$stage/.build/ampbulld"
install -m 755 Scripts/system.sh Scripts/menu.sh Scripts/check-download.sh "$stage/Scripts/"
install -m 644 Resources/com.hassant.ampbull.menu.plist Resources/com.hassant.ampbull.powerd.plist "$stage/Resources/"
install -m 755 Scripts/release-install.sh "$stage/install.sh"
install -m 755 Scripts/release-uninstall.sh "$stage/uninstall.sh"
install -m 644 LICENSE CHANGELOG.md README.md CONTRIBUTING.md GLOSSARY.md SECURITY.md "$stage/"
install -m 644 docs/install.md docs/help.md docs/technical.md "$stage/docs/"
install -m 644 docs/images/ampbull-banner.jpg "$stage/docs/images/"
cat > "$stage/README.txt" <<TEXT
AmpBull $version

Read docs/install.md before installing. You need administrator approval.
AmpBull has no Developer ID signature or Apple notarisation. macOS may block it.

Install: after verifying the ZIP, open Terminal in this folder and run ./install.sh
Remove:  open Terminal in this folder and run ./uninstall.sh

Keep this folder for removal. A disk image with macOS Installer is also available for this version.
Guide: https://github.com/hassant/ampbull/blob/$ref/docs/install.md
TEXT
check_signatures "$stage/.build"

# ditto keeps permissions and code signatures intact inside the ZIP.
(cd dist && ditto -c -k --keepParent AmpBull AmpBull-macOS.zip)
/bin/bash Scripts/make-dmg.sh "$version" "$minimum"
(cd dist && shasum -a 256 AmpBull-macOS.dmg AmpBull-macOS.zip > SHA256SUMS)

{
    cat <<NOTES
[Download AmpBull for Mac]($download) · [Installation guide](https://github.com/hassant/ampbull/blob/$ref/docs/install.md) · [Removal and help](https://github.com/hassant/ampbull/blob/$ref/docs/help.md#remove-ampbull)

Open **AmpBull-macOS.dmg**, then double-click **Install AmpBull.pkg**. You need a MacBook with macOS $minimum or newer and administrator approval for the power service. One download supports Apple silicon and Intel.

[Check the download](https://github.com/hassant/ampbull/blob/$ref/docs/install.md#verify-your-download) · [If Gatekeeper blocks AmpBull](https://github.com/hassant/ampbull/blob/$ref/docs/install.md#if-gatekeeper-blocks-ampbull)

## What changed

NOTES
    awk -v version="$version" '/^## / { current = ($2 == version); next } current' CHANGELOG.md
    cat <<NOTES

## SHA-256 checksums

\`\`\`text
$(cat dist/SHA256SUMS)
\`\`\`
NOTES
} > dist/release-notes.md
/bin/bash Tests/PackageTests.sh
echo "PASS packaged AmpBull $version for Apple silicon and Intel in dist/"

#!/bin/bash
# Inspect the finished downloads as an ordinary user, without installing either package.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $EUID != 0 ]] || exit 1
fixture=$(mktemp -d "$PWD/.build/packages.XXXXXXXX")
volume=$fixture/image
mounted=false
cleanup() {
    if $mounted; then hdiutil detach -quiet "$volume" || exit 1; fi
    rm -rf "$fixture"
}
trap cleanup EXIT

(cd dist && shasum -a 256 -c SHA256SUMS)
grep -Fq '/docs/install.md#if-gatekeeper-blocks-ampbull)' dist/release-notes.md
grep -Fxq '## If Gatekeeper blocks AmpBull' docs/install.md
if [[ -z ${RELEASE_TAG:-} ]]; then
    grep -Fq '](AmpBull-macOS.dmg)' dist/release-notes.md
else
    grep -Fq "/releases/download/$RELEASE_TAG/AmpBull-macOS.dmg)" dist/release-notes.md
fi
for file in AmpBull-macOS.dmg AmpBull-macOS.zip; do
    digest=$(cd dist && shasum -a 256 "$file")
    grep -Fxq "$digest" dist/SHA256SUMS
    grep -Fxq "$digest" dist/release-notes.md
done
ditto -x -k dist/AmpBull-macOS.zip "$fixture"
zip=$fixture/AmpBull
[[ -x $zip/install.sh && -x $zip/uninstall.sh ]] || exit 1
cmp Scripts/release-install.sh "$zip/install.sh"
cmp Scripts/release-uninstall.sh "$zip/uninstall.sh"
for file in README.md GLOSSARY.md SECURITY.md CONTRIBUTING.md docs/*.md docs/images/ampbull-banner.jpg; do
    cmp "$file" "$zip/$file"
done
/bin/bash "$zip/Scripts/check-download.sh" install
hdiutil verify -quiet dist/AmpBull-macOS.dmg
hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$volume" dist/AmpBull-macOS.dmg
mounted=true
version=$(plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - Resources/Info.plist)
for name in Install Remove; do
    action=install
    if [[ $name == Remove ]]; then action=uninstall; fi
    pkgutil --expand-full "$volume/$name AmpBull.pkg" "$fixture/$name"
    xml=$fixture/$name/Distribution
    component=$fixture/$name/component.pkg
    scripts=$component/Scripts
    [[ $(xmllint --xpath 'string(//options/@hostArchitectures)' "$xml") == arm64,x86_64 ]] || exit 1
    [[ $(xmllint --xpath 'string(//domains/@enable_anywhere)' "$xml") == false ]] || exit 1
    [[ $(xmllint --xpath 'string(//domains/@enable_currentUserHome)' "$xml") == false ]] || exit 1
    [[ $(xmllint --xpath 'string(//domains/@enable_localSystem)' "$xml") == true ]] || exit 1
    [[ $(xmllint --xpath 'string(//os-version/@min)' "$xml") == "$minimum" ]] || exit 1
    [[ $(xmllint --xpath 'string(/pkg-info/@identifier)' "$component/PackageInfo") == "com.hassant.ampbull.$action" ]] || exit 1
    [[ $(xmllint --xpath 'string(/pkg-info/@version)' "$component/PackageInfo") == "$version" ]] || exit 1
    [[ $(xmllint --xpath 'string(/pkg-info/@auth)' "$component/PackageInfo") == root ]] || exit 1
    [[ -s $fixture/$name/Resources/Welcome.txt ]] || exit 1
    [[ -x $scripts/postinstall && $(<"$scripts/action") == "$action" ]] || exit 1
    cmp Scripts/pkg-postinstall.sh "$scripts/postinstall"
    for file in Scripts/{system,menu,check-download}.sh Resources/com.hassant.ampbull.*.plist; do
        cmp "$file" "$scripts/$file"
        cmp "$file" "$zip/$file"
    done
    /bin/bash "$scripts/Scripts/check-download.sh" "$action"
done
[[ ! -e $fixture/Remove/component.pkg/Scripts/.build ]] || exit 1
for payload in "$fixture/Install/component.pkg/Scripts/.build" "$zip/.build"; do
    codesign --verify --strict --all-architectures -R='identifier "com.hassant.ampbull"' "$payload/AmpBull.app"
    codesign --verify --strict --all-architectures -R='identifier "com.hassant.ampbull.powerd"' "$payload/ampbulld"
    cmp .build/ampbulld "$payload/ampbulld"
    cmp .build/AmpBull.app/Contents/MacOS/AmpBull "$payload/AmpBull.app/Contents/MacOS/AmpBull"
done
echo 'PASS mounted disk image, Installer packages, ZIP, release checksums and signed binaries'

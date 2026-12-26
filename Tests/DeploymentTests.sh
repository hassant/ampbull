#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=.build/AmpBull.app
client=$app/Contents/MacOS/AmpBull
power=Resources/com.hassant.ampbull.powerd.plist
menu=Resources/com.hassant.ampbull.menu.plist

codesign --verify --strict -R='identifier "com.hassant.ampbull"' "$app"
codesign --verify --strict -R='identifier "com.hassant.ampbull.powerd"' .build/ampbulld
[[ -f $app/Contents/_CodeSignature/CodeResources ]]
[[ $(plutil -extract LSUIElement raw -o - "$app/Contents/Info.plist") == true ]]
[[ $(plutil -extract CFBundleDisplayName raw -o - "$app/Contents/Info.plist") == AmpBull ]]
[[ $(plutil -extract CFBundleExecutable raw -o - "$app/Contents/Info.plist") == AmpBull ]]
[[ $(plutil -extract CFBundleIconFile raw -o - "$app/Contents/Info.plist") == AmpBull.icns ]]
icon=$app/Contents/Resources/AmpBull.icns
[[ -s $icon ]]
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - "$app/Contents/Info.plist")
for executable in "$client" .build/ampbulld; do
    [[ $(xcrun vtool -show-build "$executable" | awk '$1=="minos" {print $2}') == "$minimum" ]]
done
for job in "$menu" "$power"; do
    label=$(plutil -extract Label raw -o - "$job")
    [[ $job == "Resources/$label.plist" ]]
    [[ $(plutil -extract RunAtLoad raw -o - "$job") == true ]]
done
[[ $(plutil -extract ProgramArguments.0 raw -o - "$menu") == '/Applications/AmpBull.app/Contents/MacOS/AmpBull' ]]
[[ $(plutil -extract ProgramArguments.0 raw -o - "$power") == /Library/PrivilegedHelperTools/com.hassant.ampbull.powerd ]]
[[ $(plutil -extract KeepAlive raw -o - "$power") == true ]]
[[ $(plutil -extract KeepAlive.SuccessfulExit raw -o - "$menu") == false ]]
report=$("$client" status)
grep -q '^Sleep override: ' <<< "$report"
grep -q '^Thermal state: ' <<< "$report"
grep -q '^AmpBull claim: ' <<< "$report"
[[ $("$client" --help) == 'Usage: ampbull [status|auto|off]' ]]
status=0; "$client" invalid >/dev/null 2>&1 || status=$?
[[ $status == 64 ]]
status=0; .build/ampbulld invalid || status=$?
[[ $status == 64 ]]
[[ $EUID != 0 ]] || { echo 'Run checks as the console user.' >&2; exit 1; }
status=0; .build/ampbulld || status=$?
[[ $status == 77 ]]
status=0; .build/ampbulld --release || status=$?
[[ $status == 77 ]]
echo 'PASS bundle, service, login item, status and privilege boundaries'

# Source only the functions. The system, login items and power settings are never test targets.
source Scripts/menu.sh
source Scripts/system.sh
fixture=$(mktemp -d "$PWD/.build/installer.XXXXXXXX")
trap 'rm -rf "$fixture"' EXIT
iconutil -c iconset -o "$fixture/check.iconset" "$icon"
for size in 16 32 128 256 512; do
    for scale in '' '@2x'; do
        [[ -s $fixture/check.iconset/icon_${size}x${size}${scale}.png ]]
    done
done
echo 'PASS Finder icon metadata and ten standard image representations'
label=com.hassant.ampbull.powerd
account=$EUID
state=$fixture/state
app=$fixture/AmpBull.app
client=$app/Contents/MacOS/AmpBull
helper=$fixture/helper
cli=$fixture/ampbull
job=$fixture/$label.plist

pmset() { printf '%s\n' "$settings"; }
settings=$'System-wide power settings:\nCurrently in use:'
saved_is_clear
settings=$'System-wide power settings:\n SleepDisabled 0\nCurrently in use:'
saved_is_clear
for bad in 'SleepDisabled 0' 'SleepDisabled 1' 'sleepdisabled 0' 'SleepDisabled='; do
    if (settings+=$'\n'"$bad"; saved_is_clear); then exit 1; fi
done
if (settings='System-wide power settings:'; saved_is_clear); then exit 1; fi

sleep() { :; }
launchctl() { printf '%s\n' "$reply"; }
reply=$'\tstate = running\n\t\tstate = active'
require_running system/fixture
reply=$'\tstate = not running\n\t\tstate = running'
if (require_running system/fixture) 2>/dev/null; then exit 1; fi
(
    absent() { return 0; }
    launchctl() { [[ $2 == "system/$peer" ]]; }
    pgrep() {
        if [[ $1 == -ix ]]; then grep -ixEq "$2" <<< "$proc"; else grep -Eq "$2" <<< "$proc"; fi
    }
    peer=none; proc=caffeinate; check_controllers
    if (peer=com.macminimode.daemon; check_controllers) 2>/dev/null; then exit 1; fi
    for proc in Amphetamine MacBull 'python3 -ISB ./lid_test.py --live'; do
        if (check_controllers) 2>/dev/null; then exit 1; fi
    done
)
echo 'PASS controller conflicts, saved settings and launchd startup checks'

# Copy the real signed files without changing ownership, using only the temporary destinations above.
install() {
    if [[ $1 == -d ]]; then mkdir -m 755 "${!#}"; else /usr/bin/install -m "$2" "${@: -2}"; fi
}
launchctl() { [[ $1 == bootstrap && $3 == "$job" ]]; }
set +e
(
    set -Ee
    check_helper() { touch "$fixture/checked"; return 1; }
    install_files
)
status=$?
set -e
[[ $status == 1 && -f $fixture/checked ]]
for file in "$app" "$helper" "$job" "$state" "$cli"; do absent "$file"; done
install_files
[[ -x $client && -x $helper && $(readlink "$cli") == "$client" ]]
cmp "$icon" "$app/Contents/Resources/AmpBull.icns"
mkdir "$state/control/automatic" "$state/owned"
rm "$helper"
printf '#!/bin/bash\nexit 1\n' > "$helper"
chmod 755 "$helper"
launchctl() {
    case $1 in
        print) echo 'state = running'; echo 'pid = 123' ;;
        bootout) [[ ! -d $state/control/automatic ]] && touch "$fixture/stopped" ;;
        bootstrap) [[ -e $fixture/stopped && -d $state/owned ]] && touch "$fixture/recovery" ;;
        *) return 1 ;;
    esac
}
kill() { return 1; }
if (stop_service) 2>/dev/null; then exit 1; fi
[[ -f $fixture/recovery && -x $helper && -f $job && -d $state/owned ]]
cat > "$helper" <<'RELEASE'
#!/bin/bash
[[ $1 == --release ]] && rmdir "$(dirname "$0")/state/owned"
RELEASE
if (kill() { return 0; }; stop_service) 2>/dev/null; then exit 1; fi
[[ -d $state/owned ]]
stop_service
remove_files
for file in "$app" "$helper" "$job" "$state" "$cli"; do absent "$file"; done
echo 'PASS staged installation, rollback, single-writer shutdown and failed-release recovery'

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=.build/AmpBull.app
client=$app/Contents/MacOS/AmpBull
power=Resources/com.hassant.ampbull.powerd.plist
menu=Resources/com.hassant.ampbull.menu.plist

codesign --verify --strict -R='identifier "com.hassant.ampbull"' "$app"
codesign --verify --strict -R='identifier "com.hassant.ampbull.powerd"' .build/ampbulld
# macOS Bash 3.2 can continue after a standalone [[ ... ]] fails under set -e.
[[ -f $app/Contents/_CodeSignature/CodeResources ]] || exit 1
[[ $(plutil -extract LSUIElement raw -o - "$app/Contents/Info.plist") == true ]] || exit 1
[[ $(plutil -extract CFBundleDisplayName raw -o - "$app/Contents/Info.plist") == AmpBull ]] || exit 1
[[ $(plutil -extract CFBundleExecutable raw -o - "$app/Contents/Info.plist") == AmpBull ]] || exit 1
version=$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")
build=$(plutil -extract CFBundleVersion raw -o - "$app/Contents/Info.plist")
awk -v version="$version" '
    /^## / { current = ($2 == version) }
    current && /^- [^[:space:]]/ { found = 1 }
    END { exit !found }
' CHANGELOG.md || { echo "Missing release notes for AmpBull $version" >&2; exit 1; }
[[ $(plutil -extract CFBundleIconFile raw -o - "$app/Contents/Info.plist") == AmpBull.icns ]] || exit 1
icon=$app/Contents/Resources/AmpBull.icns
[[ -s $icon ]] || exit 1
minimum=$(plutil -extract LSMinimumSystemVersion raw -o - "$app/Contents/Info.plist")
for executable in "$client" .build/ampbulld; do
    [[ $(xcrun vtool -show-build "$executable" | awk '$1=="minos" {print $2}' | sort -u) == "$minimum" ]] || exit 1
done
for job in "$menu" "$power"; do
    label=$(plutil -extract Label raw -o - "$job")
    [[ $job == "Resources/$label.plist" ]] || exit 1
    [[ $(plutil -extract RunAtLoad raw -o - "$job") == true ]] || exit 1
done
[[ $(plutil -extract ProgramArguments.0 raw -o - "$menu") == '/Applications/AmpBull.app/Contents/MacOS/AmpBull' ]] || exit 1
[[ $(plutil -extract ProgramArguments.0 raw -o - "$power") == /Library/PrivilegedHelperTools/com.hassant.ampbull.powerd ]] || exit 1
[[ $(plutil -extract KeepAlive raw -o - "$power") == true ]] || exit 1
[[ $(plutil -extract KeepAlive.SuccessfulExit raw -o - "$menu") == false ]] || exit 1
report=$("$client" status)
grep -q '^Sleep override: ' <<< "$report"
grep -q '^Thermal state: ' <<< "$report"
grep -q '^AmpBull claim: ' <<< "$report"
[[ $("$client" --help) == 'Usage: ampbull [status|auto|off|--version]' ]] || exit 1
reported=$("$client" --version)
[[ $reported == "AmpBull $version ($build)" ]] || exit 1
status=0; "$client" invalid >/dev/null 2>&1 || status=$?
[[ $status == 64 ]] || exit 1
status=0; .build/ampbulld invalid || status=$?
[[ $status == 64 ]] || exit 1
[[ $EUID != 0 ]] || { echo 'Run checks as the console user.' >&2; exit 1; }
status=0; .build/ampbulld || status=$?
[[ $status == 77 ]] || exit 1
status=0; .build/ampbulld --release || status=$?
[[ $status == 77 ]] || exit 1
echo 'PASS bundle, service, login item, status and privilege boundaries'

# Source only the functions. The system, login items and power settings are never test targets.
source Scripts/menu.sh
source Scripts/system.sh
fixture=$(mktemp -d "$PWD/.build/installer.XXXXXXXX")
trap 'rm -rf "$fixture"' EXIT
ln -s "$PWD/$client" "$fixture/ampbull"
linked=$(PATH="$fixture" ampbull --version)
[[ $linked == "$reported" ]] || fail 'The CLI link reported the wrong version.'
rm "$fixture/ampbull"
iconutil -c iconset -o "$fixture/check.iconset" "$icon"
for size in 16 32 128 256 512; do
    for scale in '' '@2x'; do
        [[ -s $fixture/check.iconset/icon_${size}x${size}${scale}.png ]] || exit 1
    done
done
echo 'PASS Finder icon metadata and ten standard image representations'
account=$EUID
state=$fixture/state
app=$fixture/AmpBull.app
client=$app/Contents/MacOS/AmpBull
helper=$fixture/helper
cli=$fixture/ampbull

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
wait_until_running system/fixture
reply=$'\tstate = not running\n\t\tstate = running'
if wait_until_running system/fixture; then exit 1; fi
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

(
    HOME=$fixture/home
    label=com.hassant.ampbull.menu
    agent=$HOME/Library/LaunchAgents/$label.plist
    loaded=$fixture/menu-loaded
    launchctl() {
        case $1:$2 in
            print:system/com.hassant.ampbull.powerd) echo 'state = running' ;;
            "print:gui/$EUID/$label")
                if [[ $startup == unknown ]]; then return 1; fi
                if [[ ! -e $loaded ]]; then echo "Could not find service \"$label\"" >&2; return 113; fi
                if [[ $startup == ready ]]; then echo 'state = running'; else echo 'state = not running'; fi ;;
            "bootstrap:gui/$EUID")
                [[ $startup != refused && $3 == "$agent" ]] || return 1
                touch "$loaded" ;;
            "bootout:gui/$EUID/$label") [[ $startup != stuck ]] && rm -f "$loaded" ;;
            *) return 1 ;;
        esac
    }
    for startup in refused timeout; do
        if (install_menu) 2>/dev/null || ! absent "$agent" || ! absent "$loaded"; then
            echo "FAIL menu rollback after startup $startup" >&2
            exit 1
        fi
    done
    startup=stuck
    if (install_menu) 2>/dev/null || ! absent "$agent" || [[ ! -e $loaded ]]; then
        echo 'FAIL failed bootout left a new login item on disk' >&2
        exit 1
    fi
    startup=unknown
    if (install_menu) 2>/dev/null; then exit 1; fi
    absent "$agent"
    [[ -f $loaded ]] || exit 1
    startup=ready
    if (install_menu) 2>/dev/null; then exit 1; fi
    absent "$agent"
    rm "$loaded"
    install_menu
    if (install_menu) 2>/dev/null; then exit 1; fi
    [[ -f $loaded ]] || exit 1
    cmp "Resources/$label.plist" "$agent"
    for kind in file link; do
        if [[ $kind == file ]]; then touch "$cli"; else ln -s "$fixture/other" "$cli"; fi
        if (uninstall_menu) 2>/dev/null; then exit 1; fi
        [[ -f $loaded ]] || exit 1
        cmp "Resources/$label.plist" "$agent"
        rm "$cli"
    done
    uninstall_menu
    absent "$agent"
    absent "$loaded"
)
echo 'PASS menu rollback, retry, CLI conflicts and existing login item preservation'

# Copy the real signed files without changing ownership, using only the temporary destinations above.
label=com.hassant.ampbull.powerd
job=$fixture/$label.plist
check_service_job "$power" "$label" "/Library/PrivilegedHelperTools/$label"
if (check_service_job "$menu" "$label" "/Library/PrivilegedHelperTools/$label") 2>/dev/null; then exit 1; fi
if (check_service_job "$power" "$label" "$helper") 2>/dev/null; then exit 1; fi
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
[[ $status == 1 && -f $fixture/checked ]] || exit 1
for file in "$app" "$helper" "$job" "$state" "$cli"; do absent "$file"; done
install_files
[[ -x $client && -x $helper && $(readlink "$cli") == "$client" ]] || exit 1
cmp "$icon" "$app/Contents/Resources/AmpBull.icns"
mkdir "$state/control/automatic" "$state/owned"
rm "$helper"
printf '#!/bin/bash\nexit 1\n' > "$helper"
chmod 755 "$helper"
job_status=0
job_info=$'state = running\npid = 123'
process_status=1
bootout_status=0
pgrep() {
    [[ $1 == -u && $2 == 0 && $3 == -f && $4 == "^${helper//./[.]}"* ]] || return 2
    return "$process_status"
}
launchctl() {
    case $1 in
        print) printf '%s\n' "$job_info"; return "$job_status" ;;
        bootout) [[ $bootout_status == 0 && ! -d $state/control/automatic ]] && touch "$fixture/stopped" ;;
        bootstrap) [[ -e $fixture/stopped && -d $state/owned ]] && touch "$fixture/recovery" ;;
        *) return 1 ;;
    esac
}
kill() { return 1; }
if (stop_service) 2>/dev/null; then exit 1; fi
[[ -f $fixture/recovery && -x $helper && -f $job && -d $state/owned ]] || exit 1
cat > "$helper" <<'RELEASE'
#!/bin/bash
[[ $1 == --release ]] && rmdir "$(dirname "$0")/state/owned"
RELEASE
if (kill() { return 0; }; stop_service) 2>/dev/null; then exit 1; fi
[[ -d $state/owned ]] || exit 1
must_keep_claim() {
    if (stop_service) 2>/dev/null || [[ ! -d $state/owned ]]; then
        echo "FAIL released without confirming shutdown: $1" >&2
        exit 1
    fi
}
bootout_status=1
must_keep_claim 'bootout failed'
bootout_status=0
job_status=1
job_info='Could not query the service'
must_keep_claim 'service query failed'
job_status=113
must_keep_claim 'unrecognised service response'
job_status=0
job_info='state = running'
process_status=0
must_keep_claim 'missing PID with a running helper'
# On a retry the job can be gone before its previous process has exited.
job_status=113
job_info="Could not find service \"$label\" in domain for system"
must_keep_claim 'helper still exiting after bootout'
process_status=2
must_keep_claim 'process lookup failed'
process_status=0
sleep() { [[ -d $state/owned ]] || exit 1; process_status=1; }
stop_service
[[ $process_status == 1 ]] || exit 1
remove_files
for file in "$app" "$helper" "$job" "$state" "$cli"; do absent "$file"; done
echo 'PASS staged installation, rollback, single-writer shutdown and failed-release recovery'

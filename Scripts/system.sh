#!/bin/bash
# Run only the system installation as admin. The menu and mode switch run as the console user.
set -Eeuo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
umask 022

fail() { echo "AmpBull: $*" >&2; exit 1; }
check_app() { codesign --verify --strict -R='identifier "com.hassant.ampbull"' "$1"; }
check_helper() { codesign --verify --strict -R='identifier "com.hassant.ampbull.powerd"' "$1"; }
absent() { [[ ! -e $1 && ! -L $1 ]]; }

check_service_job() {
    local plist=$1 expected_label=$2 expected_helper=$3
    [[ $(plutil -extract Label raw -o - "$plist") == "$expected_label" ]] || fail 'Unexpected service label.'
    [[ $(plutil -extract ProgramArguments.0 raw -o - "$plist") == "$expected_helper" ]] || fail 'Unexpected service executable.'
}

no_process() {
    local status=0
    pgrep "$@" >/dev/null || status=$?
    [[ $status == 1 ]] || fail 'Cannot rule out another sleep controller. Stop other sleep managers before installing.'
}

check_controllers() {
    local other
    for other in com.macminimode.daemon com.hassant.macawake.powerd; do
        if ! absent "/Library/LaunchDaemons/$other.plist" || launchctl print "system/$other" >/dev/null 2>&1; then
            fail "Remove the existing sleep service first: $other"
        fi
    done
    no_process -ix 'macmini-moded|MacMiniMode|Amphetamine|Caffeine|CaffeineHelper|KeepingYouAwake|MacAwake|MacBull|AmpBull'
    no_process -f '(^|[/[:space:]])lid_test[.]py[[:space:]]+--live([[:space:]]|$)'
}

saved_is_clear() {
    pmset -g | awk '
        /^System-wide power settings:$/ { if (NR != 1) bad=1; header=1 }
        /^Currently in use:$/ { current++ }
        tolower($0) ~ /sleepdisabled/ { if (++n > 1 || NF != 2 || $1 != "SleepDisabled" || $2 !~ /^0$/) bad=1 }
        END { exit (!header || current != 1 || bad) }'
}

remove_files() {
    # Do not follow or recursively remove anything in the user-controlled mode directory.
    for path in "$state/control/automatic" "$state/control" "$state"; do
        absent "$path" || rmdir "$path"
    done
    rm -f "$job" "$helper" "$cli"
    rm -rf "$app"
}

install_files() {
    # No opt-in exists until the user step runs. The service is loaded last.
    mkdir -m 755 "$state"
    trap 'trap - ERR; remove_files; exit 1' ERR
    install -d -m 755 -o "$account" -g staff "$state/control"
    mkdir -m 755 "$app" "$app/Contents" "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/_CodeSignature"
    install -m 755 .build/AmpBull.app/Contents/MacOS/AmpBull "$client"
    install -m 644 .build/AmpBull.app/Contents/Info.plist "$app/Contents/Info.plist"
    install -m 644 .build/AmpBull.app/Contents/Resources/AmpBull.icns "$app/Contents/Resources/AmpBull.icns"
    install -m 644 .build/AmpBull.app/Contents/_CodeSignature/CodeResources "$app/Contents/_CodeSignature/CodeResources"
    install -m 755 -o root -g wheel .build/ampbulld "$helper"
    install -m 644 -o root -g wheel "Resources/$label.plist" "$job"
    check_app "$app"
    check_helper "$helper"
    ln -s "$client" "$cli"
    launchctl bootstrap system "$job"
    trap - ERR
}

service_running() {
    local pid=$1 status=0
    if [[ $pid =~ ^[1-9][0-9]*$ ]] && kill -0 "$pid" 2>/dev/null; then return 0; fi
    # A retry after bootout may no longer have a launchd PID. Check the full executable path.
    pgrep -u 0 -f "^${helper//./[.]}([[:space:]]|$)" >/dev/null || status=$?
    [[ $status -le 1 ]] || fail 'Cannot verify service shutdown. Keep the lid open and retry removal.'
    return "$status"
}

stop_service() {
    local info pid='' status=0 attempts=0
    # A failed restoration must never restart a service that is still opted in.
    absent "$state/control/automatic" || rmdir "$state/control/automatic"
    info=$(launchctl print "system/$label" 2>&1) || status=$?
    if [[ $status == 0 ]]; then
        pid=$(awk '$1 == "pid" && $2 == "=" {print $3; exit}' <<< "$info")
        launchctl bootout "system/$label" || fail 'Could not stop the service. Keep the lid open and retry removal.'
    elif [[ $status != 113 || $info != *"Could not find service \"$label\""* ]]; then
        fail 'Cannot check the power service. Keep the lid open and retry removal.'
    fi
    # Do not run a second writer while the old process is still restoring sleep.
    while service_running "$pid"; do
        (( ++attempts <= 120 )) || fail 'Service still stopping. Keep the lid open and retry removal.'
        sleep 0.25
    done
    if ! absent "$state/owned"; then
        if ! "$helper" --release; then
            if [[ -f $job && -x $helper ]]; then
                launchctl bootstrap system "$job" || echo 'Automatic recovery could not restart.' >&2
            fi
            fail 'Sleep restoration failed. Keeping recovery files. Leave the lid open.'
        fi
    fi
}

[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0
cd "$(dirname "$0")/.."
[[ $EUID == 0 ]] || fail 'Administrator approval required.'
[[ $# == 2 && $2 =~ ^[1-9][0-9]*$ && $2 == "$(stat -f %u /dev/console)" ]] || fail 'Invalid console user.'
account=$2
label=com.hassant.ampbull.powerd
job=/Library/LaunchDaemons/$label.plist
helper=/Library/PrivilegedHelperTools/$label
state=/private/var/db/com.hassant.ampbull
app='/Applications/AmpBull.app'
client=$app/Contents/MacOS/AmpBull
cli=/usr/local/bin/ampbull

case $1 in
install)
    check_app .build/AmpBull.app
    check_helper .build/ampbulld
    check_service_job "Resources/$label.plist" "$label" "$helper"
    for path in "$job" "$helper" "$state" "$app" "$cli"; do
        absent "$path" || fail "$path already exists. Uninstall the existing copy first."
    done
    if launchctl print "system/$label" >/dev/null 2>&1; then fail 'The power service is already loaded.'; fi
    check_controllers
    [[ $(ioreg -r -c IOPMrootDomain -d 1 -a | plutil -extract 0.AppleClamshellState raw -o - -) == false ]] || fail 'Open the lid.'
    [[ $(ioreg -r -c IOPMrootDomain -d 1 -a | plutil -extract 0.SleepDisabled raw -o - -) == false ]] || fail 'Unknown or active sleep override.'
    saved_is_clear || fail 'Saved sleep setting is not clear.'

    for path in /usr/local /usr/local/bin /Library/PrivilegedHelperTools; do
        [[ ! -L $path ]] || fail "Unexpected link: $path"
        [[ -d $path ]] || mkdir -m 755 "$path"
    done
    install_files
    ;;
uninstall)
    for path in "$app" "$state" "$state/control" "$state/control/automatic" "$helper" "$job"; do
        [[ ! -L $path ]] || fail "Unexpected link: $path"
    done
    absent "$app" || check_app "$app"
    absent "$cli" || [[ $(readlink "$cli") == "$client" ]] || fail 'The CLI link belongs to another app.'
    absent "$job" || [[ $(plutil -extract Label raw -o - "$job") == "$label" ]] || fail 'Unexpected service label.'
    absent "$state/control" || [[ $(stat -f %u "$state/control") == "$account" ]] || fail 'Wrong user.'
    if ! absent "$helper"; then
        [[ $(stat -f '%u:%Lp' "$helper") == 0:755 ]] || fail 'Unexpected service permissions.'
        check_helper "$helper"
    fi
    stop_service
    remove_files
    ;;
*) fail 'Expected install or uninstall.' ;;
esac

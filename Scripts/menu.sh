#!/bin/bash
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
fail() { echo "AmpBull: $*" >&2; exit 1; }

wait_until_running() {
    local info
    for _ in {1..12}; do
        if info=$(launchctl print "$1" 2>/dev/null) &&
            [[ $(awk '$1 == "state" && $2 == "=" {print $3; exit}' <<< "$info") == running ]]; then
            return 0
        fi
        sleep 0.25
    done
    return 1
}

menu_loaded() {
    local info status=0
    info=$(launchctl print "gui/$EUID/$label" 2>&1) || status=$?
    if [[ $status == 0 ]]; then return 0; fi
    if [[ $status == 113 && $info == *"Could not find service \"$label\""* ]]; then return 1; fi
    fail 'Cannot check the menu service. Keep the lid open.'
}

check_menu_absent() {
    [[ ! -e $agent && ! -L $agent ]] || fail 'The menu is already installed.'
    if menu_loaded; then fail 'The menu is already running.'; fi
}

install_menu() {
    local target=gui/$EUID/$label reason='The menu did not start. Automatic mode has not been requested.'
    wait_until_running system/com.hassant.ampbull.powerd || fail 'The power service did not start. Automatic mode has not been requested.'
    mkdir -p "$HOME/Library/LaunchAgents"
    check_menu_absent
    install -m 644 "Resources/$label.plist" "$agent"
    if launchctl bootstrap "gui/$EUID" "$agent"; then
        if wait_until_running "$target"; then return 0; fi
        launchctl bootout "$target" || reason='Could not unload the new menu job. Keep the lid open.'
    fi
    rm -f "$agent"
    fail "$reason"
}

uninstall_menu() {
    local client=/Applications/AmpBull.app/Contents/MacOS/AmpBull
    [[ ! -L $agent ]] || fail 'Unexpected login item link.'
    [[ ! -e $agent || $(plutil -extract Label raw -o - "$agent") == "$label" ]] || fail 'Wrong login item.'
    # A conflicting CLI would stop system removal. Keep the menu available to turn Automatic off.
    if [[ -e $cli || -L $cli ]]; then
        [[ -L $cli && $(readlink "$cli") == "$client" ]] || fail 'The CLI link belongs to another app.'
    else
        client=''
    fi
    if menu_loaded; then launchctl bootout "gui/$EUID/$label"; fi
    if [[ -n $client && -x $client ]]; then
        "$client" off || echo 'The service must verify sleep restoration before removal.' >&2
    fi
    rm -f "$agent"
}

[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0
cd "$(dirname "$0")/.."
label=com.hassant.ampbull.menu
agent=$HOME/Library/LaunchAgents/$label.plist
cli=/usr/local/bin/ampbull
[[ $EUID != 0 && $EUID == "$(stat -f %u /dev/console)" ]] || fail 'Run as the signed-in console user.'

case ${1:-} in
preflight)
    check_menu_absent
    ;;
install)
    install_menu
    if ! "$cli" auto; then
        "$cli" off || fail 'Could not verify normal sleep. Keep the lid open.'
        fail 'Activation failed; normal sleep restored.'
    fi
    ;;
uninstall)
    uninstall_menu
    ;;
*) fail 'Expected preflight, install or uninstall.' ;;
esac

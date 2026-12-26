#!/bin/bash
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
fail() { echo "AmpBull: $*" >&2; exit 1; }

require_running() {
    local info
    for _ in {1..12}; do
        if info=$(launchctl print "$1" 2>/dev/null) &&
            [[ $(awk '$1 == "state" && $2 == "=" {print $3; exit}' <<< "$info") == running ]]; then
            return 0
        fi
        sleep 0.25
    done
    fail "$1 did not start. Automatic mode has not been requested."
}

[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0
cd "$(dirname "$0")/.."
label=com.hassant.ampbull.menu
agent=$HOME/Library/LaunchAgents/$label.plist
cli=/usr/local/bin/ampbull
[[ $EUID != 0 && $EUID == "$(stat -f %u /dev/console)" ]] || fail 'Run as the signed-in console user.'

case ${1:-} in
preflight)
    [[ ! -e $agent && ! -L $agent ]] || fail 'The menu is already installed.'
    if launchctl print "gui/$EUID/$label" >/dev/null 2>&1; then fail 'The menu is already running.'; fi
    ;;
install)
    [[ ! -e $agent && ! -L $agent ]] || fail 'Refusing to overwrite an existing login item.'
    require_running system/com.hassant.ampbull.powerd
    mkdir -p "$HOME/Library/LaunchAgents"
    install -m 644 "Resources/$label.plist" "$agent"
    launchctl bootstrap "gui/$EUID" "$agent"
    require_running "gui/$EUID/$label"
    if ! "$cli" auto; then
        "$cli" off || fail 'Could not verify normal sleep. Keep the lid open.'
        fail 'Activation failed; normal sleep restored.'
    fi
    ;;
uninstall)
    [[ ! -L $agent ]] || fail 'Unexpected login item link.'
    [[ ! -e $agent || $(plutil -extract Label raw -o - "$agent") == "$label" ]] || fail 'Wrong login item.'
    if launchctl print "gui/$EUID/$label" >/dev/null 2>&1; then launchctl bootout "gui/$EUID/$label"; fi
    if [[ -x $cli && $(readlink "$cli") == '/Applications/AmpBull.app/Contents/MacOS/AmpBull' ]]; then
        "$cli" off || echo 'The service must verify sleep restoration before removal.' >&2
    fi
    rm -f "$agent"
    ;;
*) fail 'Expected preflight, install or uninstall.' ;;
esac

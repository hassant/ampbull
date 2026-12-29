#!/bin/bash
# macOS Installer runs this script as root. Only the console user may manage the menu or select a mode.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
umask 022
fail() { echo "AmpBull: $*" >&2; exit 1; }

console_menu() (
    # Installer's working and temporary directories can be private to root.
    unset TMPDIR
    cd /
    launchctl asuser "$account" /usr/bin/sudo -n -H -u "#$account" -- /bin/bash "$menu_root/Scripts/menu.sh" "$1"
)

run_package() {
    case $1 in
    install)
        console_menu preflight || return 1
        /bin/bash Scripts/system.sh install "$account" || return 1
        if ! console_menu install; then
            # Roll back only when the menu is provably absent. Preserve an existing or uncertain login item.
            if console_menu preflight; then
                /bin/bash Scripts/system.sh uninstall "$account" || return 1
                fail 'The menu did not start. The new system service was removed.'
            fi
            fail 'The system service was installed. Keep the lid open and follow the recovery steps in AmpBull Help.'
        fi
        ;;
    uninstall)
        console_menu uninstall || return 1
        /bin/bash Scripts/system.sh uninstall "$account"
        ;;
    *) fail 'Expected install or uninstall.' ;;
    esac
}

[[ ${BASH_SOURCE[0]} == "$0" ]] || return 0
[[ $EUID == 0 && ${3:-} == / ]] || fail 'Use macOS Installer on the current startup disk.'
cd "$(dirname "$0")"
action=$(<action)
/bin/bash Scripts/check-download.sh "$action"
account=$(stat -f %u /dev/console)
if [[ ! $account =~ ^[1-9][0-9]*$ ]] || ! launchctl print "gui/$account" >/dev/null; then
    fail 'Sign in to the Mac and open the package from Finder.'
fi

# The user needs read access to just the menu script and its plist. Never run the privileged script from this copy.
menu_root=$(mktemp -d /private/tmp/com.hassant.ampbull.XXXXXXXX)
trap 'rm -rf "$menu_root"' EXIT
mkdir -m 755 "$menu_root/Scripts" "$menu_root/Resources"
install -m 644 Scripts/menu.sh "$menu_root/Scripts/"
install -m 644 Resources/com.hassant.ampbull.menu.plist "$menu_root/Resources/"
chmod 755 "$menu_root"
run_package "$action"

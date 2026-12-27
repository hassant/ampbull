#!/bin/bash
# Remove AmpBull. Runs the same steps as `make uninstall`.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
fail() { echo "AmpBull: $*" >&2; exit 1; }
cd "$(dirname "$0")"
[[ $EUID != 0 ]] || fail 'Run ./uninstall.sh as yourself, without sudo. It asks for your password when it needs it.'
[[ -f Scripts/system.sh && -f Scripts/menu.sh ]] || fail 'Run this from the AmpBull folder you installed from.'

/bin/bash Scripts/menu.sh uninstall
sudo /bin/bash Scripts/system.sh uninstall "$(id -u)"
echo 'AmpBull has been removed and normal sleep is restored.'

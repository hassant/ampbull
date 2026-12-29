#!/bin/bash
# Install the prebuilt AmpBull download. Runs the same steps as `make install` without building.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
fail() { echo "AmpBull: $*" >&2; exit 1; }
cd "$(dirname "$0")"
[[ $EUID != 0 ]] || fail 'Run ./install.sh as yourself, without sudo. It asks for your password when it needs it.'
/bin/bash Scripts/check-download.sh install
/bin/bash Scripts/menu.sh preflight
echo 'AmpBull: Enter your Mac login password to add the background service. Nothing appears while you type.'
sudo /bin/bash Scripts/system.sh install "$(id -u)"
/bin/bash Scripts/menu.sh install || {
    echo 'AmpBull: The system service was installed. Keep the lid open and follow the recovery steps in docs/help.md before retrying.' >&2
    exit 1
}
echo "AmpBull is installed. Look for the bull head near the clock. To remove it, keep this folder: $PWD"

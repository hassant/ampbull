# How AmpBull works

[Home](../README.md) · [Install](install.md) · [Help and removal](help.md)

The app and command line share an unprivileged Swift client. A separate `launchd` service makes the system-level change required for closed-lid operation. The normal [idle-sleep assertion](https://developer.apple.com/documentation/iokit/kiopmassertiontypepreventuseridlesystemsleep) alone does not cover closing a MacBook. See the [glossary](../GLOSSARY.md) for terminology.

## Build and test

Use a local checkout and current Apple developer tools. Run as the signed-in user, not root.

```sh
make build     # Compile for the current Mac and sign locally
make check     # Build, test and check deployment without installing
```

`make build` produces `.build/AmpBull.app` and `.build/ampbulld`. It renders the Finder icon from the menu artwork, packages all ten representations with `iconutil` and signs the complete bundle. `LSMinimumSystemVersion` sets the deployment target for both executables.

`make check` exercises power transitions, thermal safeguards, notifications, the CLI and native menu. It validates the property lists, binary targets, signatures, icon set and release notes for the bundle version. It stages the signed files in a temporary directory and checks failed startup, rollback and removal with job-control fixtures. The checks do not install services or change power settings. ShellCheck runs when available.

```sh
make package   # Check the native build and create a universal disk image and ZIP in dist/
```

`make package` runs `make check` on the host, then rebuilds both executables for `arm64` and `x86_64`. It checks each slice’s deployment target, both ad hoc signatures and the app’s version. Switching `ARCHS` rebuilds the executables. The checks run on the host architecture only.

`dist/AmpBull-macOS.dmg` contains **Install AmpBull.pkg** and **Remove AmpBull.pkg**. Both use macOS Installer’s administrator authorisation. These script-only packages target the current startup disk. They call `Scripts/system.sh` as root. A temporary, root-owned folder holds only the menu script and its login item. `launchctl asuser` selects the console session and `sudo -H -u` switches to that user and home directory. Only that user runs `Scripts/menu.sh` and selects the mode. If the menu fails to start, setup removes the new system service only after confirming that the menu job and login item are absent.

`dist/AmpBull-macOS.zip` includes the same binaries and scripts, plus `install.sh`, `uninstall.sh` and the guides. The wrappers stop on an incomplete download, a failed attribute scan or quarantine before requesting privileges. Setup also checks both code signatures. Removal checks for a conflicting CLI before stopping the menu. The package checks mount the final disk image read-only, expand both packages, unpack the ZIP and compare the binaries and scripts. They do not run Installer, a login item or the system service.

GitHub runs `make package` on an Intel macOS 26 runner for pull requests targeting `main`, pushes to `main` and release builds. Both downloads include Apple silicon and Intel executables. Manual Release runs upload test artifacts only. A `v*` tag push must match the bundle version and finalised notes. The workflow records [build provenance](https://docs.github.com/en/actions/security-for-github-actions/using-artifact-attestations/using-artifact-attestations-to-establish-provenance-for-builds) for both downloads and creates a **draft** with the DMG, ZIP and `SHA256SUMS`. There is no Developer ID signing or notarisation. The disk image and Installer packages are unsigned. CI cannot establish Gatekeeper acceptance or qualify hardware.

## Command line

```sh
ampbull status   # Mode, power source, lid, thermal state, live override and ownership
ampbull --version # App version and build from the bundle
ampbull off      # Release AmpBull's override
ampbull auto     # Select Automatic, subject to the power and heat checks
```

If `/usr/local/bin` is not in your `PATH`, use `/usr/local/bin/ampbull`. An off setting is not proof of sleep: other applications, system assertions and connected displays can still affect it. There is no battery force-on setting. The app neither controls the screen lock nor changes display brightness.

## Power policy

Automatic requires IOKit to report AC power, a readable lid and sleep switch, and a nominal or fair thermal state. An adapter can supply power without charging the battery. Battery, UPS and unknown sources do not qualify. Serious, critical and unknown thermal levels block the override. The thermal guard never requests sleep on AC.

- The menu and CLI run as the console user. They request Automatic by creating an empty directory in a dedicated control directory. They never run privileged commands. The menu uses notifications and short retries during changes. It has no repeating refresh timer in a settled state with healthy observers. A missing observer triggers a 60-second fallback. **Show Power Details** draws from the latest sample. The menu reuses its header while the visible status stays the same.
- A root service listens for changes to power source, thermal state and mode. When the menu receives a wake notification, it asks the service to check again. The hint carries no settings. The service reads the actual state itself.
- The service schedules fallback checks for missed events: about 5 seconds while holding the override, 60 seconds on battery and 5 minutes when off. Recovery or unavailable power or mode observers use a one-second interval. Stable operation needs no repeated `pmset` commands.
- The sleep switch is **system-wide**, not scoped to the charger. The service checks the saved and live switch before taking a root-owned claim. It runs `/usr/bin/pmset -a disablesleep 1` or `0` on transitions and verifies both readings, allowing for delayed live updates. It will not take over an existing override.
- On loss of AC, excess heat, unreadable sensors, opt-out or shutdown, the service releases its own override. The menu shows **Change pending** instead of **Sleep allowed** while the claim is still clearing. After release the service checks for a closed lid, battery power and a cleared override before requesting sleep.
- If heat caused a release on AC with the lid closed, the running service remembers to check again on unplug. It verifies both the saved and live settings before asking for sleep. An unavailable reading defers the request. On battery it retries up to three times at one-second intervals, then uses the usual events and 60-second fallback. Reconnecting power during the check leaves the request pending while the Mac is still cooling. An open lid, another override or turning off Automatic cancels it. Plugging in is not a guaranteed wake trigger.
- `launchd` restarts the service after a crash. A claim survives a crash so the replacement can reconcile it. Do not delete the helper, claim or job by hand. A failed write or loss of the service can otherwise leave the persistent switch on, including across reboot.

## Verify the installed state

```sh
ampbull status
/usr/bin/pmset -g batt
/usr/bin/pmset -g | grep SleepDisabled
/usr/sbin/ioreg -r -c IOPMrootDomain -d 1 | grep -E 'SleepDisabled|AppleClamshellState'
launchctl print system/com.hassant.ampbull.powerd
launchctl print "gui/$(id -u)/com.hassant.ampbull.menu"
```

On AC in Automatic with normal readings, expect an AmpBull claim, a live override of `on` and saved `SleepDisabled 1`. Off, on battery or paused for heat, expect no claim, `off` and `0`. A clean system can omit the saved key. If readings disagree, keep the lid open. Start with `ampbull off`. If another app owns the override, use that app to release it.

## System-only recovery

Use this only if installation reported **The system service was installed** and the menu was already present or could not be checked. Keep the lid open. Use the installing account and the matching source or ZIP folder. For a Finder installation, get the matching source from the official release. Verify the source before running any command as an administrator. Remove the newly added system files without touching the existing menu job or login item:

```sh
sudo /bin/bash Scripts/system.sh uninstall "$(id -u)"
```

This removes the system service, app and command-line link. Resolve the existing menu conflict before trying another install. For a completed installation, use [normal removal](help.md#remove-ampbull) instead.

## Recovery after a failed removal

Start with [normal removal](help.md#remove-ampbull). The uninstaller clears the opt-in and unloads the service. It checks the reported process ID and the root service executable, even on a retry when the job is no longer listed. If the service query fails, the process check fails or the old process is still running after 30 seconds, removal stops before a second helper can run. Keep the lid open and the recovery files in place.

Once shutdown is confirmed, the uninstaller verifies restoration of a claimed override before deleting system files. If restoration fails, it retains the recovery files and attempts to restart the service with Automatic off. Verify the service and both readings above before retrying removal.

**Only if you have confirmed that AmpBull left the switch on and its service is stopped**, use `sudo /usr/bin/pmset -a disablesleep 0`. This changes a system-wide setting. Do not use it to override another controller. Recheck both readings before closing the lid.

## Installed files

| Installed component | Location |
| --- | --- |
| Menu and command-line executable | `/Applications/AmpBull.app` |
| CLI link | `/usr/local/bin/ampbull` |
| User login item | `~/Library/LaunchAgents/com.hassant.ampbull.menu.plist` |
| Service job | `/Library/LaunchDaemons/com.hassant.ampbull.powerd.plist` |
| Service executable | `/Library/PrivilegedHelperTools/com.hassant.ampbull.powerd` |
| Control and ownership directories | `/private/var/db/com.hassant.ampbull` |

## Physical qualification

Before releasing, use the browser-downloaded candidate on the maintainer’s Mac with permission. Check the macOS security prompts, removal of the prior version, installation, **About AmpBull**, login item ownership, mode changes and removal after reopening the disk image. Keep the lid open through setup and removal. A blocked package or service is a failed qualification. Leave the Mac’s security controls enabled.

In an attended trial of **AmpBull 1.0.1 (build 3)** on one Apple silicon MacBook, the locked Mac stayed reachable with the lid closed on AC and no external display. macOS recorded sleep 5.1 seconds after switching to battery, an eight-second background wake, then further sleep until the lid opened.

After reopening on battery, both the saved and live overrides were off and AmpBull had no claim. Reconnecting power restored Automatic operation without restarting the menu or service. The timing is one observation, not a guarantee. This trial did not cover other hardware, heat events or restart behaviour.

Save your work first. With supervision and a second device, confirm the locked Mac stays reachable on AC with the lid closed. Then confirm the lid is registered closed **before** disconnecting every power source. Wait at least 30 seconds before reopening on battery. Check `pmset -g log` for an actual sleep between those events, and confirm both saved and live overrides are off. A disconnected remote client alone is inconclusive. Reconnect power and verify that Automatic resumes at a normal temperature. Never deliberately overheat the Mac.

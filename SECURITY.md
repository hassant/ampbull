# Report a security concern

Use [GitHub’s private reporting form](https://github.com/hassant/ampbull/security/advisories/new). Please don’t post security details in a public issue, pull request or screenshot.

Include the AmpBull version, macOS version, what you expected, what you observed and any safe steps to reproduce it. Remove personal details, passwords, serial numbers and unrelated logs. Never run a test that could put a Mac or its data at risk.

Security fixes target the latest release. Check [Releases](https://github.com/hassant/ampbull/releases) for updates.

## If your Mac may be staying awake unexpectedly

Keep the lid open and the Mac on a hard, ventilated surface. Choose **Allow Normal Sleep** in the bull menu. If the status still says sleep is disabled, follow the [recovery guide](docs/help.md). Don’t put the Mac in a bag or delete the background service by hand.

## What runs with administrator privileges?

The menu and command line run as you. An administrator installs a separate system service that manages the Mac’s sleep setting. Both Finder packages run setup or removal scripts with administrator privileges. The ZIP asks for permission to run the system script. AmpBull does not need your GitHub credentials or a saved administrator password.

Only use [official releases](https://github.com/hassant/ampbull/releases). The disk image and Installer packages are unsigned. The app and service have ad hoc signatures and no Developer ID or notarisation. [Verify the download](docs/install.md#verify-your-download) before granting access. For developer identity warnings, follow the [Gatekeeper guide](docs/install.md#if-gatekeeper-blocks-ampbull). Leave system protections enabled. See [how it works](docs/technical.md).

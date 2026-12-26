# Help improve AmpBull

You don’t need to write code. Tell us which step was confusing, what the bull menu said, or what you expected your Mac to do.

- [Report a bug or suggest a change](https://github.com/hassant/ampbull/issues/new/choose). Include only the details needed to understand the problem.
- [Report security concerns privately](SECURITY.md). Never post a full system log or account details.
- For permission to sell or redistribute AmpBull, [open a permission request](https://github.com/hassant/ampbull/issues/new?template=permission.yml). Wait for written approval before proceeding.

## Before sending code

AmpBull is [source-available](LICENSE), not open source. You may fork it on GitHub and submit changes here. Do not publish builds, distribute copies outside the licence or sell AmpBull without prior written permission.

Submit only original work that you have the right to contribute. By submitting a contribution for inclusion, you retain your copyright and grant Hassan Tariq a non-exclusive, worldwide, perpetual, irrevocable, royalty-free license to use, modify, reproduce, distribute, sell and sublicense your contribution as part of AmpBull, including in official releases. If you don’t agree, please share feedback instead of submitting code or artwork.

## Check a change

1. Discuss larger changes in an issue first. Keep a pull request focused on one problem.
2. Add a test for changes in behaviour. Simulate battery, heat, sensor failures and recovery; don’t change real power settings in tests.
3. In the project folder on macOS, run `make check` as your normal user. This does not install AmpBull.
4. Update the relevant guide if the steps or labels change. Describe what changed, why and what you verified in the pull request.

AmpBull uses squash merges. A short, clear pull request title makes the history easier to follow.

MIN_OS := $(shell plutil -extract LSMinimumSystemVersion raw -o - Resources/Info.plist)
SWIFTC = xcrun swiftc -target $(shell uname -m)-apple-macosx$(MIN_OS) -swift-version 5 -warnings-as-errors -parse-as-library
POWER = Sources/Shared.swift $(wildcard Sources/Power/*.swift)
MENU = Sources/Shared.swift $(wildcard Sources/Menu/*.swift)
APP = .build/AmpBull.app
CLIENT = $(APP)/Contents/MacOS/AmpBull
ICON = $(APP)/Contents/Resources/AmpBull.icns
DAEMON = .build/ampbulld

.PHONY: build test check install uninstall
build: $(CLIENT) $(DAEMON)

$(ICON): Sources/Menu/BullIcon.swift Scripts/MakeIcon.swift Makefile
	mkdir -p $(APP)/Contents/Resources .build/AmpBull.iconset
	$(SWIFTC) $(filter %.swift,$^) -o .build/make-icon
	.build/make-icon .build/AmpBull.iconset
	iconutil -c icns -o $@ .build/AmpBull.iconset

$(CLIENT): $(MENU) Sources/Client.swift Resources/Info.plist $(ICON) Makefile
	mkdir -p $(APP)/Contents/MacOS
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	$(SWIFTC) -O $(MENU) Sources/Client.swift -o $@
	codesign --force --sign - --timestamp=none $(APP)

$(DAEMON): $(POWER) Resources/Info.plist Makefile
	mkdir -p .build
	$(SWIFTC) -O $(POWER) -o $@
	codesign --force --sign - --timestamp=none --identifier com.hassant.ampbull.powerd $@

test:
	mkdir -p .build
	$(SWIFTC) -D TESTING $(POWER) Tests/PowerTests.swift -o .build/test-power
	.build/test-power
	$(SWIFTC) -D TESTING Sources/Shared.swift Sources/Client.swift Tests/ClientTests.swift -o .build/test-client
	.build/test-client
	$(SWIFTC) $(MENU) Tests/MenuTests.swift -o .build/test-menu
	.build/test-menu

check: build test
	plutil -lint Resources/*.plist
	@for f in Scripts/*.sh Tests/*.sh; do /bin/bash -n "$$f" || exit 1; done
	@if command -v shellcheck >/dev/null; then shellcheck Scripts/*.sh Tests/*.sh; fi
	/bin/bash Tests/DeploymentTests.sh

install: check
	/bin/bash Scripts/menu.sh preflight
	sudo /bin/bash Scripts/system.sh install "$$(id -u)"
	/bin/bash Scripts/menu.sh install || { \
		echo 'AmpBull: The system service was installed. Keep the lid open and follow the recovery steps in docs/help.md before retrying.' >&2; \
		exit 1; \
	}

uninstall:
	/bin/bash Scripts/menu.sh uninstall
	sudo /bin/bash Scripts/system.sh uninstall "$$(id -u)"

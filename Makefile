MIN_OS := $(shell plutil -extract LSMinimumSystemVersion raw -o - Resources/Info.plist)
SWIFTFLAGS = -swift-version 5 -warnings-as-errors -parse-as-library
SWIFTC = xcrun swiftc -target $(shell uname -m)-apple-macosx$(MIN_OS) $(SWIFTFLAGS)
# The shipped executables. Use ARCHS='arm64 x86_64' for a universal release build.
ARCHS ?= $(shell uname -m)
POWER = Sources/Shared.swift $(wildcard Sources/Power/*.swift)
MENU = Sources/Shared.swift $(wildcard Sources/Menu/*.swift)
APP = .build/AmpBull.app
CLIENT = $(APP)/Contents/MacOS/AmpBull
ICON = $(APP)/Contents/Resources/AmpBull.icns
DAEMON = .build/ampbulld

# Compile $(1) once per architecture in ARCHS and merge the results into $(2).
define compile
for arch in $(ARCHS); do xcrun swiftc -target $$arch-apple-macosx$(MIN_OS) $(SWIFTFLAGS) -O $(1) -o $(2).$$arch || exit 1; done
$(if $(word 2,$(ARCHS)),lipo -create $(foreach a,$(ARCHS),$(2).$(a)) -output $(2) && rm -f $(foreach a,$(ARCHS),$(2).$(a)),mv -f $(2).$(strip $(ARCHS)) $(2))
endef

.PHONY: build test check package install uninstall FORCE
build: $(CLIENT) $(DAEMON)

# Rebuild both binaries when switching between native and universal builds.
.build/archs: FORCE
	mkdir -p .build
	@test "$$(cat $@ 2>/dev/null)" = "$(ARCHS)" || echo "$(ARCHS)" > $@

$(ICON): Sources/Menu/BullIcon.swift Scripts/MakeIcon.swift Makefile
	mkdir -p $(APP)/Contents/Resources .build/AmpBull.iconset
	$(SWIFTC) $(filter %.swift,$^) -o .build/make-icon
	.build/make-icon .build/AmpBull.iconset
	iconutil -c icns -o $@ .build/AmpBull.iconset

$(CLIENT): $(MENU) Sources/Client.swift Resources/Info.plist $(ICON) Makefile .build/archs
	mkdir -p $(APP)/Contents/MacOS
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	$(call compile,$(MENU) Sources/Client.swift,$@)
	codesign --force --sign - --timestamp=none $(APP)

$(DAEMON): $(POWER) Resources/Info.plist Makefile .build/archs
	mkdir -p .build
	$(call compile,$(POWER),$@)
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
	/bin/bash Tests/InstallerTests.sh

# Build, test and stage the prebuilt download in dist/. Used by the release workflow.
package:
	/bin/bash Scripts/package.sh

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

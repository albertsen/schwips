APP        := build/Schwips.app
BIN        := .build/release/schwips
MCP_BIN    := .build/release/schwips-mcp
CATALOG    := Resources/Localizable.xcstrings
INSTALLED  := /Applications/Schwips.app
LSREGISTER := /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
XCSTRINGSTOOL := xcrun xcstringstool
SOURCES    := $(shell find Sources -name '*.swift') Package.swift
STRINGS_DIR := $(CURDIR)/build/strings

# Signing. The app is sandboxed and signed with the Apple Development
# certificate. It uses no restricted entitlement (no iCloud yet), so no
# provisioning profile is needed.
SIGN_ID      := Apple Development
MCP_ID       := de.juergenalbertsen.schwips.mcp
ENTITLEMENTS := Resources/Schwips.entitlements

# Releasing. The download is signed with the Developer ID certificate and
# notarized with the credentials stored under NOTARY_PROFILE
# (`xcrun notarytool store-credentials`).
RELEASE_SIGN_ID := Developer ID Application
NOTARY_PROFILE  ?= Schwips
VERSION          = $(shell /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)
RELEASE_DIR     := build/release
RELEASE_APP     := $(RELEASE_DIR)/dmg/Schwips.app
DMG              = $(RELEASE_DIR)/Schwips-$(VERSION).dmg

.DEFAULT_GOAL := build

.PHONY: build app release install test strings icon clean

# Rebuilt only when a source file is newer than the binary.
$(BIN) $(MCP_BIN): $(SOURCES)
	swift build -c release

build: $(BIN)

# Builds the signed bundle at $(1) with the identity $(2): the binary,
# schwips-mcp (the MCP server agents start; not sandboxed, and signed before the
# bundle, whose seal covers it), Info.plist, the icon and the compiled catalog
# (en.lproj, de.lproj) in the main bundle, where SwiftUI and the core find their
# texts. Signed with the hardened runtime and the sandbox entitlements. $(3) is
# run on the two binaries before signing.
define bundle
	rm -rf $(1)
	mkdir -p $(1)/Contents/MacOS $(1)/Contents/Resources
	cp $(BIN) $(1)/Contents/MacOS/Schwips
	cp $(MCP_BIN) $(1)/Contents/MacOS/schwips-mcp
	$(3) $(1)/Contents/MacOS/Schwips $(1)/Contents/MacOS/schwips-mcp
	cp Resources/Info.plist $(1)/Contents/Info.plist
	cp Resources/AppIcon.icns $(1)/Contents/Resources/AppIcon.icns
	$(XCSTRINGSTOOL) compile $(CATALOG) --output-directory $(1)/Contents/Resources
	codesign --force --options runtime --identifier $(MCP_ID) --sign "$(2)" $(1)/Contents/MacOS/schwips-mcp
	codesign --force --options runtime --entitlements $(ENTITLEMENTS) --sign "$(2)" $(1)
endef

BUNDLE_INPUTS := $(BIN) $(MCP_BIN) $(CATALOG) Resources/Info.plist Resources/AppIcon.icns $(ENTITLEMENTS)

# build/Schwips.app, for working on it.
app: $(BUNDLE_INPUTS)
	$(call bundle,$(APP),$(SIGN_ID),@true)
	$(LSREGISTER) -f $(APP)

# build/release/Schwips-<version>.dmg, the download: the app without debug
# symbols (they name folders of the build machine) beside a link to
# Applications, signed, notarized by Apple and stapled. Publishes nothing.
release: $(BUNDLE_INPUTS)
	rm -rf $(RELEASE_DIR)
	$(call bundle,$(RELEASE_APP),$(RELEASE_SIGN_ID),strip -S)
	ln -s /Applications $(RELEASE_DIR)/dmg/Applications
	hdiutil create -volname Schwips -srcfolder $(RELEASE_DIR)/dmg -format UDZO $(DMG)
	codesign --sign "$(RELEASE_SIGN_ID)" --timestamp $(DMG)
	xcrun notarytool submit $(DMG) --keychain-profile $(NOTARY_PROFILE) --wait
	xcrun stapler staple $(DMG)
	spctl --assess --type open --context context:primary-signature --verbose $(DMG)
	-$(LSREGISTER) -u $(CURDIR)/$(RELEASE_APP)

# Replaces /Applications/Schwips.app. Only on the user's request.
install: app
	rm -rf $(INSTALLED)
	cp -R $(APP) $(INSTALLED)
	$(LSREGISTER) -u $(CURDIR)/$(APP)
	$(LSREGISTER) -f $(INSTALLED)

test:
	swift test

# Syncs the texts the compiler finds (String(localized:), Text literals) into
# the catalog. New keys arrive without translations; add English and German.
strings:
	rm -rf $(STRINGS_DIR) build/strings-build
	mkdir -p $(STRINGS_DIR)
	swift build --scratch-path build/strings-build \
		-Xswiftc -emit-localized-strings -Xswiftc -emit-localized-strings-path -Xswiftc $(STRINGS_DIR)
	$(XCSTRINGSTOOL) sync $(CATALOG) --stringsdata $(STRINGS_DIR)/*.stringsdata

# Redraws the app icon (Scripts/make-icon.swift) into Resources/AppIcon.icns,
# which is committed, so `make app` needs no drawing step.
icon:
	rm -rf build/AppIcon.iconset
	mkdir -p build
	swift Scripts/make-icon.swift build/AppIcon.iconset
	iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns

clean:
	rm -rf .build build

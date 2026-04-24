.PHONY: run build production dmg clean

PRODUCT_NAME := SpeakLoudApp
APP_BUNDLE := SpeakLoud.app
DIST := dist
BUNDLE_ID ?= com.stackriot.SpeakLoud
CODESIGN_IDENTITY ?= -
INFO_PLIST := Packaging/Info.plist

run:
	swift run $(PRODUCT_NAME)

build:
	swift build

production:
	swift build -c release --product $(PRODUCT_NAME)
	@set -e; \
	BIN_DIR=$$(swift build -c release --product $(PRODUCT_NAME) --show-bin-path); \
	EXEC="$$BIN_DIR/$(PRODUCT_NAME)"; \
	test -f "$$EXEC"; \
	rm -rf "$(DIST)/$(APP_BUNDLE)"; \
	mkdir -p "$(DIST)/$(APP_BUNDLE)/Contents/MacOS"; \
	cp "$$EXEC" "$(DIST)/$(APP_BUNDLE)/Contents/MacOS/$(PRODUCT_NAME)"; \
	cp "$(INFO_PLIST)" "$(DIST)/$(APP_BUNDLE)/Contents/Info.plist"; \
	/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $(BUNDLE_ID)" "$(DIST)/$(APP_BUNDLE)/Contents/Info.plist"; \
	printf '%s' 'APPL????' > "$(DIST)/$(APP_BUNDLE)/Contents/PkgInfo"; \
	codesign --force --deep --sign "$(CODESIGN_IDENTITY)" "$(DIST)/$(APP_BUNDLE)"

dmg: production
	hdiutil create -volname "SpeakLoud" -srcfolder "$(DIST)/$(APP_BUNDLE)" -ov -format UDZO "$(DIST)/SpeakLoud.dmg"

clean:
	swift package clean
	rm -rf "$(DIST)"

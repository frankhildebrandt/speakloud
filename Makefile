.PHONY: run build production dmg clean

PRODUCT_NAME := SpeakLoudApp
APP_BUNDLE := SpeakLoud.app
DIST := dist
DEV_DIST := $(DIST)/debug
BUNDLE_ID ?= com.stackriot.SpeakLoud
CODESIGN_IDENTITY ?= -
INFO_PLIST := Packaging/Info.plist

run:
	@BIN_DIR=$$(swift build --product $(PRODUCT_NAME) --show-bin-path); \
	rm -f "$$BIN_DIR/$(PRODUCT_NAME)"
	swift build --product $(PRODUCT_NAME)
	@set -e; \
	BIN_DIR=$$(swift build --product $(PRODUCT_NAME) --show-bin-path); \
	EXEC="$$BIN_DIR/$(PRODUCT_NAME)"; \
	test -f "$$EXEC"; \
	rm -rf "$(DEV_DIST)/$(APP_BUNDLE)"; \
	mkdir -p "$(DEV_DIST)/$(APP_BUNDLE)/Contents/MacOS"; \
	cp "$$EXEC" "$(DEV_DIST)/$(APP_BUNDLE)/Contents/MacOS/$(PRODUCT_NAME)"; \
	cp "$(INFO_PLIST)" "$(DEV_DIST)/$(APP_BUNDLE)/Contents/Info.plist"; \
	/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $(BUNDLE_ID)" "$(DEV_DIST)/$(APP_BUNDLE)/Contents/Info.plist"; \
	printf '%s' 'APPL????' > "$(DEV_DIST)/$(APP_BUNDLE)/Contents/PkgInfo"; \
	codesign --force --deep --sign "$(CODESIGN_IDENTITY)" "$(DEV_DIST)/$(APP_BUNDLE)"; \
	open -W "$(DEV_DIST)/$(APP_BUNDLE)"

build:
	swift build

production:
	@BIN_DIR=$$(swift build -c release --product $(PRODUCT_NAME) --show-bin-path); \
	rm -f "$$BIN_DIR/$(PRODUCT_NAME)"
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

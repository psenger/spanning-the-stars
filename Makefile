.PHONY: help run build bundle dmg release-prepare release-dmg release-draft release clean test ladder bench

APP_NAME = Spanning the Stars
BUNDLE_ID ?= dev.psenger.SpanningTheStars
VERSION = $(shell tr -d '[:space:]' < VERSION)
RELEASE_REF ?= origin/main
NOTARY_PROFILE ?= spanning-notary
GITHUB_REPO ?= psenger/spanning-the-stars
SPARKLE_KEYCHAIN_ACCOUNT ?= spanning-the-stars
export RELEASE_VERSION RELEASE_BUMP RELEASE_REF NOTARY_PROFILE NOTARY_KEYCHAIN SIGNING_IDENTITY BUNDLE_ID GITHUB_REPO SWIFT_BUILD_FLAGS SPARKLE_KEYCHAIN_ACCOUNT SPARKLE_PUBLIC_ED_KEY SPARKLE_ED_PRIVATE_KEY_FILE

BENCH_ARGS ?= --a 4 --b 3 --games 200 --players 2 --seed 42
XCODE_DERIVED_DATA ?= $(HOME)/Library/Developer/Xcode/DerivedData

help:
	@printf '%-48s %s\n' \
		'make help' 'List available targets' \
		'make run' 'Run the macOS app from source' \
		'make build' 'Compile the Swift package in release mode' \
		'make bundle' 'Build the ad-hoc signed app bundle in build/' \
		'make dmg' 'Build a universal ad-hoc Release DMG at build/SpanningTheStars-<version>.dmg' \
		'make release-prepare RELEASE_BUMP=patch|minor|major' 'Bump VERSION and cut CHANGELOG.md' \
		'make release-prepare RELEASE_VERSION=x.y.z' 'Set explicit VERSION and cut CHANGELOG.md' \
		'make release-dmg' 'Build, Developer ID sign, notarize, staple, and verify universal DMG' \
		'make release-draft' 'Upload the verified DMG to a GitHub release draft' \
		'make release' 'Publish the verified DMG and its v<version> tag on GitHub' \
		'make clean' 'Remove .build/, build/, and project Xcode DerivedData' \
		'make test' 'Run the Swift test suite' \
		'make ladder' 'Run the short AI difficulty ladder' \
		'make bench' 'Run a headless tournament (override BENCH_ARGS to choose the matchup)'

run:
	swift run SpanningTheStars

build:
	swift build -c release $(SWIFT_BUILD_FLAGS)

bundle:
	scripts/bundle.sh release

dmg:
	UNIVERSAL=1 OUTPUT_DIR=build/release /bin/bash scripts/bundle.sh release
	rm -rf build/dmg
	mkdir -p build/dmg
	ditto "build/release/$(APP_NAME).app" "build/dmg/$(APP_NAME).app"
	ln -s /Applications build/dmg/Applications
	hdiutil create -volname "$(APP_NAME)" -srcfolder build/dmg -ov -format UDZO "build/SpanningTheStars-$(VERSION).dmg"
	@echo "Built build/SpanningTheStars-$(VERSION).dmg"

release-prepare:
	/bin/bash scripts/prepare-release.sh

release-dmg:
	/bin/bash scripts/release-mac.sh dmg

release-draft:
	/bin/bash scripts/release-mac.sh draft

release:
	/bin/bash scripts/release-mac.sh publish

clean:
	$(RM) -r .build build
	@if [ -d "$(XCODE_DERIVED_DATA)" ]; then \
		find "$(XCODE_DERIVED_DATA)" -mindepth 1 -maxdepth 1 -type d \
			\( -name 'SpanningTheStars-*' -o -name 'spanning-the-stars-*' \) \
			-exec $(RM) -r {} +; \
	fi

test:
	swift test $(SWIFT_BUILD_FLAGS)

ladder:
	scripts/ladder.sh

bench:
	swift run -c release Tournament $(BENCH_ARGS)

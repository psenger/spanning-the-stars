#!/bin/bash
# Builds a release binary and assembles "build/Spanning the Stars.app" (ad-hoc signed).
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/make-icon.sh
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

APP="build/Spanning the Stars.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/SpanningTheStars" "$APP/Contents/MacOS/SpanningTheStars"
for b in "$BIN_DIR"/*.bundle; do
    cp -R "$b" "$APP/Contents/Resources/"
done
cp build/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp LICENSE "$APP/Contents/Resources/LICENSE"

GAME_SOURCE="Sources/SpanningTheStars"
HELP_BOOK="$APP/Contents/Resources/SpanningTheStars.help"
swiftc scripts/build-help.swift "$GAME_SOURCE/Theme/HelpReference.swift" \
    "$GAME_SOURCE/Theme/CodexBlock.swift" -o build/build-help
build/build-help "$GAME_SOURCE/Resources" "$HELP_BOOK"
HELP_ENGLISH="$HELP_BOOK/Contents/Resources/en.lproj"
hiutil -I lsm -Caf "$HELP_ENGLISH/SpanningTheStars.helpindex" "$HELP_ENGLISH"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Spanning the Stars</string>
    <key>CFBundleDisplayName</key><string>Spanning the Stars</string>
    <key>CFBundleIdentifier</key><string>local.spanningthestars</string>
    <key>CFBundleExecutable</key><string>SpanningTheStars</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleHelpBookFolder</key><string>SpanningTheStars.help</string>
    <key>CFBundleHelpBookName</key><string>local.spanningthestars.help</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.board-games</string>
    <key>CFBundleShortVersionString</key><string>1.1.1</string>
    <key>CFBundleVersion</key><string>3</string>
    <key>LSMinimumSystemVersion</key><string>26.0</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

codesign -s - --force --deep "$APP"
echo "Built $APP"

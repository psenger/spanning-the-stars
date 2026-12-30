#!/usr/bin/env bash
# Builds the Swift package and assembles "Spanning the Stars.app".
# Usage: scripts/bundle.sh [release|debug]
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

APP_NAME="Spanning the Stars"
EXEC_NAME="SpanningTheStars"
BUNDLE_ID="${BUNDLE_ID:-dev.psenger.SpanningTheStars}"
HELP_BOOK_ID="${BUNDLE_ID}.help"
BUILD_CONFIG="${1:-release}"
APP_VERSION="${APP_VERSION:-$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")}"
BUILD_NUMBER="${BUILD_NUMBER:-$(date +%Y%m%d.%H%M)}"
OUTPUT_DIR="${OUTPUT_DIR:-${ROOT_DIR}/build}"
UNIVERSAL="${UNIVERSAL:-0}"
SIGNING_IDENTITY="${SIGNING_IDENTITY:--}"
SKIP_SIGNING="${SKIP_SIGNING:-0}"

if [[ ! "${APP_VERSION}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Error: Invalid APP_VERSION '${APP_VERSION}' (expected X.Y.Z)." >&2
    exit 1
fi

BUILD_ARGS=(-c "${BUILD_CONFIG}")
if [[ -n "${SWIFT_BUILD_FLAGS:-}" ]]; then
    read -r -a EXTRA_FLAGS <<< "${SWIFT_BUILD_FLAGS}"
    BUILD_ARGS+=("${EXTRA_FLAGS[@]}")
fi
if [[ "${UNIVERSAL}" == "1" ]]; then
    BUILD_ARGS+=(--arch arm64 --arch x86_64)
fi

scripts/make-icon.sh

echo "Building ${EXEC_NAME} (${BUILD_CONFIG}, version ${APP_VERSION}, universal=${UNIVERSAL})..."
swift build "${BUILD_ARGS[@]}" --product "${EXEC_NAME}"
BIN_DIR="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)"
EXECUTABLE="${BIN_DIR}/${EXEC_NAME}"
if [[ ! -f "${EXECUTABLE}" ]]; then
    echo "Error: Executable not found at ${EXECUTABLE}" >&2
    exit 1
fi

APP="${OUTPUT_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

rm -rf "${APP}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

cp "${EXECUTABLE}" "${MACOS_DIR}/${EXEC_NAME}"
chmod +x "${MACOS_DIR}/${EXEC_NAME}"

shopt -s nullglob
for b in "${BIN_DIR}"/*.bundle; do
    cp -R "${b}" "${RESOURCES_DIR}/"
done
shopt -u nullglob

cp build/AppIcon.icns "${RESOURCES_DIR}/AppIcon.icns"
cp LICENSE "${RESOURCES_DIR}/LICENSE"

GAME_SOURCE="Sources/SpanningTheStars"
HELP_BOOK="${RESOURCES_DIR}/SpanningTheStars.help"
swiftc scripts/build-help.swift "${GAME_SOURCE}/Theme/HelpReference.swift" \
    "${GAME_SOURCE}/Theme/CodexBlock.swift" -o build/build-help
build/build-help "${GAME_SOURCE}/Resources" "${HELP_BOOK}" "${HELP_BOOK_ID}"
HELP_ENGLISH="${HELP_BOOK}/Contents/Resources/en.lproj"
hiutil -I lsm -Caf "${HELP_ENGLISH}/SpanningTheStars.helpindex" "${HELP_ENGLISH}"

# Standard macOS bundle PkgInfo
printf 'APPL????' > "${CONTENTS_DIR}/PkgInfo"

cat > "${CONTENTS_DIR}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${EXEC_NAME}</string>
    <key>CFBundleHelpBookFolder</key>
    <string>SpanningTheStars.help</string>
    <key>CFBundleHelpBookName</key>
    <string>${HELP_BOOK_ID}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${APP_VERSION}</string>
    <key>CFBundleSignature</key>
    <string>????</string>
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>MacOSX</string>
    </array>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.games</string>
    <key>LSMinimumSystemVersion</key>
    <string>26.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 Philip A Senger</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

BUILT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${CONTENTS_DIR}/Info.plist")"
if [[ "${BUILT_VERSION}" != "${APP_VERSION}" ]]; then
    echo "Error: Built Info.plist version (${BUILT_VERSION}) does not match expected APP_VERSION (${APP_VERSION})." >&2
    exit 1
fi

if [[ "${SKIP_SIGNING}" != "1" ]]; then
    if [[ "${SIGNING_IDENTITY}" == "-" ]]; then
        codesign --force --sign - "${APP}"
    else
        if [[ -d "${CONTENTS_DIR}/Frameworks" ]]; then
            find "${CONTENTS_DIR}/Frameworks" -depth \( -name "*.framework" -o -name "*.dylib" -o -name "*.xpc" -o -name "*.app" \) -print0 | \
                while IFS= read -r -d '' nested; do
                    codesign --force --options runtime --timestamp --sign "${SIGNING_IDENTITY}" "${nested}"
                done
        fi
        codesign --force --options runtime --timestamp --sign "${SIGNING_IDENTITY}" "${APP}"
        codesign --verify --deep --strict --verbose=2 "${APP}"
    fi
fi

touch "${APP}"
echo "Built ${APP}"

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
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || date +%Y%m%d.%H%M)}"
OUTPUT_DIR="${OUTPUT_DIR:-${ROOT_DIR}/build}"
UNIVERSAL="${UNIVERSAL:-0}"
SIGNING_IDENTITY="${SIGNING_IDENTITY:--}"
SKIP_SIGNING="${SKIP_SIGNING:-0}"
SPARKLE_FEED_URL="${SPARKLE_FEED_URL:-https://github.com/psenger/spanning-the-stars/releases/latest/download/appcast.xml}"
SPARKLE_PUBLIC_ED_KEY="${SPARKLE_PUBLIC_ED_KEY:-AO/c09zqqKWE0BR82YHIrSUd4GH1OqiXC28nsms2fwc=}"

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

echo "Building ${EXEC_NAME} (${BUILD_CONFIG}, version ${APP_VERSION}, build ${BUILD_NUMBER}, universal=${UNIVERSAL})..."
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
FRAMEWORKS_DIR="${CONTENTS_DIR}/Frameworks"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

rm -rf "${APP}"
mkdir -p "${MACOS_DIR}" "${FRAMEWORKS_DIR}" "${RESOURCES_DIR}"

cp "${EXECUTABLE}" "${MACOS_DIR}/${EXEC_NAME}"
chmod +x "${MACOS_DIR}/${EXEC_NAME}"

# Embed Sparkle.framework from SwiftPM artifacts and ensure rpath resolves it.
SPARKLE_SRC="${ROOT_DIR}/.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework"
if [[ ! -d "${SPARKLE_SRC}" ]]; then
    SPARKLE_SRC="${BIN_DIR}/Sparkle.framework"
fi
if [[ ! -d "${SPARKLE_SRC}" ]]; then
    echo "Error: Sparkle.framework not found in SwiftPM artifacts or build dir." >&2
    exit 1
fi
ditto "${SPARKLE_SRC}" "${FRAMEWORKS_DIR}/Sparkle.framework"
if ! otool -l "${MACOS_DIR}/${EXEC_NAME}" | grep -q '@executable_path/../Frameworks'; then
    install_name_tool -add_rpath '@executable_path/../Frameworks' "${MACOS_DIR}/${EXEC_NAME}"
fi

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
    <key>SUAutomaticallyUpdate</key>
    <true/>
    <key>SUEnableAutomaticChecks</key>
    <true/>
    <key>SUFeedURL</key>
    <string>${SPARKLE_FEED_URL}</string>
    <key>SUPublicEDKey</key>
    <string>${SPARKLE_PUBLIC_ED_KEY}</string>
</dict>
</plist>
PLIST

BUILT_VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${CONTENTS_DIR}/Info.plist")"
if [[ "${BUILT_VERSION}" != "${APP_VERSION}" ]]; then
    echo "Error: Built Info.plist version (${BUILT_VERSION}) does not match expected APP_VERSION (${APP_VERSION})." >&2
    exit 1
fi

sign_app_inside_out() {
    local app="$1"
    local identity="$2"
    local extra_args=("${@:3}")
    local sparkle="${app}/Contents/Frameworks/Sparkle.framework"
    if [[ -d "${sparkle}" ]]; then
        while IFS= read -r -d '' x; do
            codesign --force "${extra_args[@]}" --sign "${identity}" "$x"
        done < <(find "${sparkle}" -name "*.xpc" -print0)
        while IFS= read -r -d '' x; do
            codesign --force "${extra_args[@]}" --sign "${identity}" "$x"
        done < <(find "${sparkle}" -name "Updater.app" -print0)
        while IFS= read -r -d '' x; do
            codesign --force "${extra_args[@]}" --sign "${identity}" "$x"
        done < <(find "${sparkle}" -name "Autoupdate" -type f -print0)
        codesign --force "${extra_args[@]}" --sign "${identity}" "${sparkle}"
    fi
    codesign --force "${extra_args[@]}" --sign "${identity}" "${app}"
}

if [[ "${SKIP_SIGNING}" != "1" ]]; then
    if [[ "${SIGNING_IDENTITY}" == "-" ]]; then
        sign_app_inside_out "${APP}" "-"
    else
        sign_app_inside_out "${APP}" "${SIGNING_IDENTITY}" --options runtime --timestamp
        codesign --verify --deep --strict --verbose=2 "${APP}"
    fi
fi

touch "${APP}"
echo "Built ${APP}"

#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="LinScreen"
VERSION="1.1.1"
BUILD_DIR="$SCRIPT_DIR/.build"
DIST_DIR="$ROOT_DIR/dist"
STAGE_DIR="$SCRIPT_DIR/build"
APP_BUNDLE="$STAGE_DIR/${APP_NAME}.app"
DMG_ROOT="$STAGE_DIR/dmg-root"
DMG_PATH="$DIST_DIR/${APP_NAME}-${VERSION}-macOS.dmg"
ICON_SRC="$ROOT_DIR/assets/linscreen.png"
ICONSET_DIR="$STAGE_DIR/AppIcon.iconset"

echo "==> Building ${APP_NAME} (release)..."
cd "$SCRIPT_DIR"
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
if [[ ! -x "$BIN_PATH" ]]; then
    echo "ERROR: Built binary not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> Preparing app bundle..."
rm -rf "$STAGE_DIR"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources" "$DIST_DIR"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
chmod +x "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"
cp "$SCRIPT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

if [[ -f "$ICON_SRC" ]]; then
    echo "==> Generating AppIcon.icns from assets/linscreen.png..."
    mkdir -p "$ICONSET_DIR"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "$ICON_SRC" --out "$ICONSET_DIR/icon_${size}x${size}.png" >/dev/null
        double=$((size * 2))
        sips -z "$double" "$double" "$ICON_SRC" --out "$ICONSET_DIR/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi

echo "==> Ad-hoc signing ${APP_NAME}.app..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> Creating DMG at ${DMG_PATH}..."
mkdir -p "$DMG_ROOT"
cp -R "$APP_BUNDLE" "$DMG_ROOT/"
ln -s /Applications "$DMG_ROOT/Applications"

rm -f "$DMG_PATH"
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$DMG_ROOT" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

echo "==> Writing SHA256 checksum..."
shasum -a 256 "$DMG_PATH" > "${DMG_PATH}.sha256"

echo "==> Done:"
ls -lh "$DMG_PATH" "${DMG_PATH}.sha256"

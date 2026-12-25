#!/usr/bin/env bash
# Build a double-clickable Spog Mac.app from the SwiftPM executable target.
# Usage: scripts/build_app.sh [debug|release]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-release}"
APP_NAME="Spog Mac"
APP="$ROOT/build/$APP_NAME.app"
ICON_SRC="$ROOT/assets/spog-mac-icon.png"

cd "$ROOT"

swift build -c "$CONFIG" --product SpogMacApp
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"
BIN="$BIN_DIR/SpogMacApp"

if [[ ! -x "$BIN" ]]; then
  echo "error: executable not found at $BIN" >&2
  exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/SpogMacApp"

# Convert the source PNG into a .icns. The iconset filenames are fixed by iconutil.
if [[ -f "$ICON_SRC" ]]; then
  ICONSET="$ROOT/build/AppIcon.iconset"
  rm -rf "$ICONSET"
  mkdir -p "$ICONSET"
  for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$ICON_SRC" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "$ICON_SRC" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
  rm -rf "$ICONSET"
fi

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Spog Mac</string>
    <key>CFBundleExecutable</key>
    <string>SpogMacApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.koika19.spog-mac</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Spog Mac</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.productivity</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSCameraUsageDescription</key>
    <string>Spog Mac shows a camera preview only after you press Start. Video is never recorded, saved, or sent anywhere. / Spog Mac показывает предпросмотр камеры только после нажатия кнопки. Видео не записывается, не сохраняется и никуда не отправляется.</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
</dict>
</plist>
PLIST

# Finder/resource-fork xattrs break codesign ("detritus not allowed"), so strip them first.
sign_app() {
  xattr -cr "$APP"
  codesign --force --sign - "$APP"
}

# Ad-hoc signature keeps local Gatekeeper checks quiet; it is not notarization.
sign_app

# iCloud/Finder-synced folders can re-add xattrs seconds after signing. Retry once,
# then warn: the app still launches locally, but strict verification will fail.
if ! codesign --verify --deep --strict "$APP" >/dev/null 2>&1; then
  sign_app >/dev/null 2>&1 || sign_app
fi
if ! codesign --verify --deep --strict "$APP" >/dev/null 2>&1; then
  echo "warning: the synced folder re-adds xattrs, so strict codesign verification fails." >&2
  echo "warning: local launch still works; move the .app to an unsynced folder for a strict check." >&2
fi

echo "$APP"

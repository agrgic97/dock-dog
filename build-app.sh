#!/bin/zsh
set -euo pipefail

cd "$(dirname "$0")"

APP_DIR="DockDog.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
MODULE_CACHE="/tmp/dockdog-swift-modulecache"
SDK_PATH="$(xcrun --show-sdk-path)"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$MODULE_CACHE"

echo "🐾 Kompiliere DockDog (Release)…"
swiftc \
  -O \
  -sdk "$SDK_PATH" \
  -target arm64-apple-macosx13.0 \
  -module-cache-path "$MODULE_CACHE" \
  -framework AppKit \
  -framework SwiftUI \
  -framework CoreGraphics \
  -framework IOKit \
  -framework ImageIO \
  -framework UniformTypeIdentifiers \
  Sources/DockDog/Models/*.swift \
  Sources/DockDog/Services/*.swift \
  Sources/DockDog/Rendering/*.swift \
  Sources/DockDog/Engine/*.swift \
  Sources/DockDog/Overlay/*.swift \
  Sources/DockDog/UI/*.swift \
  Sources/DockDog/App/*.swift \
  Sources/DockDog/main.swift \
  -o "$MACOS_DIR/DockDog"

chmod +x "$MACOS_DIR/DockDog"

echo "🎨 Erzeuge App-Icon…"
"$MACOS_DIR/DockDog" --generate-icon "$RESOURCES_DIR/AppIcon.icns"

cat > "$CONTENTS_DIR/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>de</string>
    <key>CFBundleDisplayName</key>
    <string>DockDog</string>
    <key>CFBundleExecutable</key>
    <string>DockDog</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>de.privat.dockdog</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>DockDog</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_DIR" >/dev/null 2>&1 || true

echo "✅ Fertig! Starte die App per Doppelklick auf $(pwd)/DockDog.app oder mit: open DockDog.app"

#!/bin/zsh
set -e

PROJ_DIR="/Users/v/.gemini/antigravity/scratch/4k-lite-mac"
APP_NAME="4K Lite"
EXEC_NAME="4KLite"
APP_BUNDLE="$PROJ_DIR/$APP_NAME.app"
MACOS_DIR="$APP_BUNDLE/Contents/MacOS"
RES_DIR="$APP_BUNDLE/Contents/Resources"
ICONSET="$PROJ_DIR/Resources/AppIcon.iconset"

if pgrep -x "$EXEC_NAME" >/dev/null 2>&1; then
    echo "Stopping running $APP_NAME..."
    pkill -TERM -x "$EXEC_NAME" || true
    sleep 0.5
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR"

echo "Generating custom AppIcon..."
swift "$PROJ_DIR/scripts/make_icon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$RES_DIR/AppIcon.icns"

cat > "$APP_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>4KLite</string>
    <key>CFBundleIdentifier</key>
    <string>com.v.4klite</string>
    <key>CFBundleName</key>
    <string>4K Lite</string>
    <key>CFBundleDisplayName</key>
    <string>4K Lite</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.video</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "Compiling $APP_NAME with swiftc -O (arm64 native)..."
swiftc -O \
    -target arm64-apple-macos13.0 \
    -framework Cocoa \
    -framework SwiftUI \
    "$PROJ_DIR/Sources/main.swift" \
    -o "$MACOS_DIR/$EXEC_NAME"

strip -x "$MACOS_DIR/$EXEC_NAME" || true
codesign --force --deep --sign - "$APP_BUNDLE"

rm -rf "/Applications/$APP_NAME.app"
cp -R "$APP_BUNDLE" "/Applications/$APP_NAME.app"

echo "Installed: /Applications/$APP_NAME.app"
du -sh "/Applications/$APP_NAME.app"

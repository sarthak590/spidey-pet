#!/usr/bin/env bash
# ==============================================================================
# Step 6: Build Release Binary & Package Double-Clickable `SpideyPet.app`
# ==============================================================================
set -euo pipefail

APP_PKG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$APP_PKG_DIR/.." && pwd)"
APP_BUNDLE="$PROJECT_ROOT/SpideyPet.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"

echo "============================================================"
echo " 1/4 Building optimized release binary (swift build -c release)"
echo "============================================================"
cd "$APP_PKG_DIR"
swift build -c release

# Locate release binary robustly across SwiftPM build layouts
BIN_PATH="$(swift build -c release --show-bin-path)/SpideyPetApp"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "Error: Could not find compiled binary at $BIN_PATH"
  exit 1
fi

echo ""
echo "============================================================"
echo " 2/4 Creating SpideyPet.app bundle structure"
echo "============================================================"
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RES_DIR/Sprites"

cp "$BIN_PATH" "$MACOS_DIR/SpideyPetApp"
chmod +x "$MACOS_DIR/SpideyPetApp"

# Copy SwiftPM resource bundle if generated + raw Sprites folder
SWIFT_BUNDLE="$(dirname "$BIN_PATH")/SpideyPetApp_SpideyPetApp.bundle"
if [[ -d "$SWIFT_BUNDLE" ]]; then
  cp -R "$SWIFT_BUNDLE" "$RES_DIR/"
fi
cp -R "$PROJECT_ROOT/sprites/frames" "$RES_DIR/Sprites/"
cp "$PROJECT_ROOT/sprites/app_icon.png" "$RES_DIR/Sprites/app_icon.png"

echo ""
echo "============================================================"
echo " 3/4 Generating macOS AppIcon.icns from pixel-art mask"
echo "============================================================"
ICONSET_DIR="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET_DIR"
SRC_ICON="$PROJECT_ROOT/sprites/app_icon.png"

for sz in 16 32 128 256 512; do
  sips -z "$sz" "$sz" "$SRC_ICON" --out "$ICONSET_DIR/icon_${sz}x${sz}.png" >/dev/null
  sz2=$((sz * 2))
  sips -z "$sz2" "$sz2" "$SRC_ICON" --out "$ICONSET_DIR/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET_DIR" -o "$RES_DIR/AppIcon.icns"
rm -rf "$(dirname "$ICONSET_DIR")"

echo ""
echo "============================================================"
echo " 4/4 Writing Info.plist & ad-hoc signing SpideyPet.app"
echo "============================================================"
cat > "$CONTENTS/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>SpideyPetApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.spideypet.desktop</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>SpideyPet</string>
    <key>CFBundleDisplayName</key>
    <string>SpideyPet</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <!-- Menu bar accessory app: floats on desktop without cluttering the Dock -->
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo ""
echo "SUCCESS! Packaged standalone macOS app:"
echo "  $APP_BUNDLE"
ls -lh "$MACOS_DIR/SpideyPetApp"

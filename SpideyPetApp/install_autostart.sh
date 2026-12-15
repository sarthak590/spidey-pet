#!/usr/bin/env bash
# ==============================================================================
# Optional: Auto-Start SpideyPet.app When You Log Into Your Mac (LaunchAgent)
# ==============================================================================
set -euo pipefail

APP_PKG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$APP_PKG_DIR/.." && pwd)"
APP_BIN="$PROJECT_ROOT/SpideyPet.app/Contents/MacOS/SpideyPetApp"
PLIST_PATH="$HOME/Library/LaunchAgents/com.spideypet.desktop.plist"

if [[ ! -x "$APP_BIN" ]]; then
  echo "Error: SpideyPet.app not built yet. Run ./SpideyPetApp/build_app.sh first."
  exit 1
fi

mkdir -p "$HOME/Library/LaunchAgents"

cat > "$PLIST_PATH" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.spideypet.desktop</string>
    <key>ProgramArguments</key>
    <array>
        <string>$APP_BIN</string>
    </array>
    <key>EnvironmentVariables</key>
    <dict>
        <key>SPIDEY_PROJECT_DIR</key>
        <string>$PROJECT_ROOT</string>
    </dict>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
</dict>
</plist>
EOF

launchctl unload "$PLIST_PATH" >/dev/null 2>&1 || true
launchctl load "$PLIST_PATH"

echo "Auto-start ENABLED! SpideyPet.app will launch automatically when you log in."
echo "LaunchAgent plist: $PLIST_PATH"
echo "To disable anytime, run: ./SpideyPetApp/uninstall_autostart.sh"

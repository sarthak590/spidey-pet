#!/usr/bin/env bash
# ==============================================================================
# Disable SpideyPet.app Login Auto-Start (Removes LaunchAgent)
# ==============================================================================
set -euo pipefail

PLIST_PATH="$HOME/Library/LaunchAgents/com.spideypet.desktop.plist"

if [[ -f "$PLIST_PATH" ]]; then
  launchctl unload "$PLIST_PATH" >/dev/null 2>&1 || true
  rm -f "$PLIST_PATH"
  echo "Auto-start DISABLED and removed: $PLIST_PATH"
else
  echo "Auto-start is not currently installed."
fi

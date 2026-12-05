#!/usr/bin/env bash
# Uninstall gdrive-vlc-streaming scripts, symlinks, and desktop launchers.

set -euo pipefail

BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
APP_DIR="$DATA_DIR/applications"
ICON_DIR="$DATA_DIR/icons/hicolor/scalable/apps"

COMMANDS=(
  gdrive-movies
  gdrive-mount
  gdrive-unmount
  gdrive-status
  gdrive-precache
  gdrive-clear-cache
)

for cmd in "${COMMANDS[@]}"; do
  rm -f "$BIN_DIR/$cmd"
done

rm -f "$APP_DIR/gdrive-mount.desktop" "$APP_DIR/gdrive-unmount.desktop"
rm -f "$ICON_DIR/gdrive-mount.svg" "$ICON_DIR/gdrive-unmount.svg"

if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t "$DATA_DIR/icons/hicolor" 2>/dev/null || true
fi

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APP_DIR" 2>/dev/null || true
fi

printf 'Removed gdrive-vlc-streaming binaries from %s, icons from %s, and desktop launchers from %s\n' "$BIN_DIR" "$ICON_DIR" "$APP_DIR"
printf 'Note: Your rclone config and VFS cache (~/.cache/rclone) were left untouched.\n'

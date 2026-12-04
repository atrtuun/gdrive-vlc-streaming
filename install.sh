#!/usr/bin/env bash
# Install gdrive-vlc-streaming scripts, command symlinks, and desktop launchers.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

COMMANDS=(
  gdrive-mount
  gdrive-unmount
  gdrive-status
  gdrive-precache
  gdrive-clear-cache
)

mkdir -p "$BIN_DIR" "$APP_DIR"

install -m 0755 "$REPO_DIR/bin/gdrive-movies" "$BIN_DIR/gdrive-movies"

for cmd in "${COMMANDS[@]}"; do
  ln -sfn "gdrive-movies" "$BIN_DIR/$cmd"
done

for tmpl in "$REPO_DIR"/desktop/*.desktop.in; do
  out_name="$(basename "$tmpl" .in)"
  sed "s|@BIN_DIR@|$BIN_DIR|g" "$tmpl" > "$APP_DIR/$out_name"
  chmod 0644 "$APP_DIR/$out_name"
done

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APP_DIR" 2>/dev/null || true
fi

printf 'Installed gdrive-movies and command symlinks to %s\n' "$BIN_DIR"
printf 'Installed desktop launchers to %s\n' "$APP_DIR"

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *)
    printf '\nNote: %s is not in your PATH. Add this to your shell profile (~/.bashrc or ~/.zshrc):\n' "$BIN_DIR"
    printf '  export PATH="%s:$PATH"\n' "$BIN_DIR"
    ;;
esac

if ! command -v rclone >/dev/null 2>&1 && [[ ! -x "$BIN_DIR/rclone" ]]; then
  printf '\nNext step: install rclone (https://rclone.org/install/) and run "rclone config" to add a remote named "gdrive".\n'
fi

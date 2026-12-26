#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_ID="${1:-io.github.juancasanueva.plugin-manager}"
DEST="$HOME/.config/omarchy/plugins/$PLUGIN_ID"

mkdir -p "$DEST"
rsync -a --delete \
  --exclude='.git' \
  --exclude='odd' \
  --exclude='test' \
  --exclude='install.sh' \
  "$REPO_DIR/" "$DEST/"

# Update manifest id if installed under a custom prefix
if [[ "$PLUGIN_ID" != "io.github.juancasanueva.plugin-manager" ]]; then
  jq --arg id "$PLUGIN_ID" '.id = $id' "$DEST/manifest.json" > "$DEST/manifest.json.tmp"
  mv "$DEST/manifest.json.tmp" "$DEST/manifest.json"
fi

# Install Mac App Store icon + desktop entry immediately
ICON_DIR="$HOME/.local/share/icons/hicolor/512x512/apps"
APPS_DIR="$HOME/.local/share/applications"
mkdir -p "$ICON_DIR" "$APPS_DIR"
cp -f "$DEST/assets/app-store-dark.png" "$ICON_DIR/app-store.png"
cp -f "$DEST/assets/app-store-light.png" "$ICON_DIR/app-store-light.png"
sed "s|@ICON@|$ICON_DIR/app-store.png|g" "$DEST/app-store.desktop" > "$APPS_DIR/app-store.desktop"
chmod 644 "$APPS_DIR/app-store.desktop"

# Register service plugin in ~/.config/omarchy/shell.json if not already enabled
SHELL_JSON="$HOME/.config/omarchy/shell.json"
if [[ -f "$SHELL_JSON" ]]; then
  if ! jq -e --arg id "$PLUGIN_ID" '(.plugins // []) | any(.id == $id)' "$SHELL_JSON" >/dev/null 2>&1; then
    jq --arg id "$PLUGIN_ID" '.plugins = ((.plugins // []) + [{"id": $id}])' "$SHELL_JSON" > "$SHELL_JSON.tmp"
    mv "$SHELL_JSON.tmp" "$SHELL_JSON"
  fi
fi

omarchy plugin validate "$DEST"
echo "Installed $PLUGIN_ID to $DEST"
echo "Reloading Omarchy shell plugins…"
omarchy-shell shell reloadPlugins >/dev/null 2>&1 || true
echo "Done! Launch with: omarchy-shell app-store toggle"

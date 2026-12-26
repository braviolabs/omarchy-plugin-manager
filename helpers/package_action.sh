#!/usr/bin/env bash
# Safe interactive package actions for the Omarchy App Store.
# Runs pacman / yay / omarchy update inside a floating terminal so sudo
# authentication and build output stay transparent and native.
set -euo pipefail

ACTION="${1:-}"
PKG="${2:-}"

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/omarchy"
DONE_FILE="$CACHE_DIR/app-store-pkg-action.done"
UPDATES_CACHE="$CACHE_DIR/app-store-pkg-updates.json"

validate_pkg() {
  local name="$1"
  [[ -n "$name" && "$name" =~ ^[a-z0-9@._+-]+$ ]] || {
    echo "Invalid package name: $name" >&2
    exit 1
  }
}

run_in_terminal() {
  local title="$1"
  shift
  local inner_cmd="$*"
  mkdir -p "$CACHE_DIR"
  local script_cmd="omarchy-show-logo 2>/dev/null || true; ${inner_cmd}; rc=\$?; rm -f '${UPDATES_CACHE}'; date +%s > '${DONE_FILE}'; if (( rc != 130 )); then omarchy-show-done \$rc 2>/dev/null || { echo; read -n 1 -s -r -p 'Press any key to close...'; }; fi"
  exec setsid uwsm-app -p OOMPolicy=continue -- xdg-terminal-exec \
    --app-id=org.omarchy.terminal \
    --title="$title" \
    -e bash -c "$script_cmd"
}

case "$ACTION" in
  install-repo)
    validate_pkg "$PKG"
    run_in_terminal "App Store — Install $PKG" \
      "echo 'Installing $PKG from official repositories…' && echo && sudo pacman -S --needed -- '$PKG'"
    ;;
  install-aur)
    validate_pkg "$PKG"
    run_in_terminal "App Store — Install $PKG (AUR)" \
      "echo 'Installing $PKG from the AUR via yay…' && echo && yay -S --needed -- '$PKG'"
    ;;
  update-pkg)
    validate_pkg "$PKG"
    run_in_terminal "App Store — Update $PKG" \
      "echo 'Updating $PKG via yay…' && echo && yay -S --needed -- '$PKG'"
    ;;
  remove)
    validate_pkg "$PKG"
    run_in_terminal "App Store — Remove $PKG" \
      "if gum confirm --default=false 'Remove package $PKG?'; then sudo pacman -R -- '$PKG'; else echo 'Cancelled.'; fi"
    ;;
  update-system)
    run_in_terminal "App Store — System Update" "omarchy update"
    ;;
  aur-tui)
    run_in_terminal "App Store — AUR Package Picker" "omarchy-pkg-aur-install"
    ;;
  pkg-tui)
    run_in_terminal "App Store — Official Package Picker" "omarchy-pkg-install"
    ;;
  *)
    echo "Usage: $0 {install-repo|install-aur|update-pkg|remove|update-system|aur-tui|pkg-tui} [package]" >&2
    exit 1
    ;;
esac

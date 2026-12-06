#!/usr/bin/env bash
# Install the NovaOS desktop (Hyprland session, theme, Nova tools) on an EXISTING Arch Linux system.
# Usage: tools/install-nova-ui.sh        (run as your normal user; it asks for sudo)
# Existing files in ~/.config are not overwritten. Log out afterwards and pick "NovaOS" in your
# display manager, or log in on tty1 and run: nova-session
set -euo pipefail

[[ -f /etc/arch-release ]] || { echo "This script is for Arch-based systems only." >&2; exit 1; }
[[ $EUID -ne 0 ]] || { echo "Run as your normal user, not root." >&2; exit 1; }

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
OV="$ROOT/build/overlay/common"
[[ -d "$OV" ]] || { echo "Run this from a checkout of the NovaOS repository." >&2; exit 1; }

echo "== Installing desktop packages =="
mapfile -t PK < <(grep -hv -e '^\s*#' -e '^\s*$' "$ROOT/build/packages/install/desktop.txt" | sort -u)
sudo pacman -S --needed "${PK[@]}"

echo "== Installing Nova tools and session entries =="
for f in nova nova-drivers nova-session nova-startup nova-menu nova-control nova-welcome; do
  sudo install -Dm755 "$OV/usr/local/bin/$f" "/usr/local/bin/$f"
done
sudo install -Dm644 "$OV/usr/share/wayland-sessions/nova.desktop" /usr/share/wayland-sessions/nova.desktop
sudo install -Dm644 "$OV/usr/share/wayland-sessions/nova-lite.desktop" /usr/share/wayland-sessions/nova-lite.desktop

sudo mkdir -p /usr/share/backgrounds && sudo cp -r "$OV/usr/share/backgrounds/nova" /usr/share/backgrounds/

echo "== Copying the NovaOS theme and configs to ~/.config (nothing is overwritten) =="
mkdir -p "$HOME/.config"
cp -rn "$OV/etc/skel/.config/." "$HOME/.config/"

echo
echo "Done. Log out, then choose NovaOS (or NovaOS (Lite) without 3D) in your login screen,"
echo "or log in on a text console (Ctrl+Alt+F3) and run: nova-session"

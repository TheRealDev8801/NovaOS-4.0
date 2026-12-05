# Live ISO: desktop and gaming editions start the NovaOS session on tty1.
if [[ -z "$WAYLAND_DISPLAY" && "$(tty)" == /dev/tty1 && -f /etc/nova-edition && "$(cat /etc/nova-edition)" != server ]]; then
  exec /usr/local/bin/nova-session
fi

# NovaOS: start the desktop on tty1 after login (never on the server edition or over SSH).
if [[ -z "${WAYLAND_DISPLAY:-}" && -z "${SSH_CONNECTION:-}" && "$(tty)" == /dev/tty1 \
      && -f /etc/nova-edition && "$(cat /etc/nova-edition)" != server ]]; then
  exec /usr/local/bin/nova-session
fi
[[ -f ~/.bashrc ]] && . ~/.bashrc

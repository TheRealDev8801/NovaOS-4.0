#!/usr/bin/env bash
# Boot a NovaOS desktop ISO under UEFI in QEMU, wait for the desktop, press a few keys and save PNG screenshots.
# Usage: tools/ci-screenshots.sh <iso>
# Needs: qemu-system-x86, ovmf, python3. The virtual GPU has no 3D, so the session runs as NovaOS Lite (labwc).
# It never fails because a screenshot is missing: the point is to look at the PNG files.
set -uo pipefail

ISO="$(readlink -f "${1:?usage: ci-screenshots.sh <iso>}")"
WORK="${WORK:-$PWD/screenshots}"
mkdir -p "$WORK"; cd "$WORK"

first() { for f in "$@"; do [[ -f "$f" ]] && { echo "$f"; return 0; }; done; return 1; }
CODE="$(first /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/ovmf/OVMF_CODE.fd)" || { echo "OVMF not found" >&2; exit 1; }
VARS_T="$(first /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd /usr/share/edk2/ovmf/OVMF_VARS.fd)" || { echo "OVMF vars not found" >&2; exit 1; }
cp "$VARS_T" vars.fd
ACCEL=(-accel tcg); [[ -w /dev/kvm ]] && ACCEL=(-accel kvm -accel tcg)

qemu-system-x86_64 -m 4G -smp 2 "${ACCEL[@]}" -vga std -display none -no-reboot \
  -nic user,model=virtio-net-pci -device qemu-xhci -device usb-kbd -device usb-tablet \
  -drive if=pflash,format=raw,readonly=on,file="$CODE" -drive if=pflash,format=raw,file=vars.fd \
  -boot order=d,menu=off -cdrom "$ISO" \
  -monitor "unix:$WORK/mon.sock,server,nowait" -serial file:serial.log &
QPID=$!

# send one command to the QEMU monitor
mon() {
  python3 - "$WORK/mon.sock" "$1" <<'PY' || true
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.settimeout(5); s.connect(sys.argv[1]); time.sleep(0.4)
try: s.recv(4096)
except Exception: pass
s.send((sys.argv[2] + "\n").encode()); time.sleep(0.8)
PY
}
shot() { mon "screendump $WORK/$1.png -f png"; echo "screenshot: $1.png"; }
key() { mon "sendkey $1"; }
typetext() {  # lowercase letters, digits, space and Enter only
  local t="$1" c
  for ((i = 0; i < ${#t}; i++)); do
    c="${t:i:1}"
    case "$c" in " ") c=spc ;; *) ;; esac
    key "$c"; sleep 0.15
  done
  key ret
}
wait_until() { while (( SECONDS < $1 )); do kill -0 "$QPID" 2>/dev/null || return 1; sleep 3; done; }

SECONDS=0
for t in 45 90 135 180 225; do
  wait_until "$t" || { echo "QEMU stopped early"; break; }
  shot "boot-$(printf '%03d' "$t")s"
done

if kill -0 "$QPID" 2>/dev/null; then
  echo "== Driving the desktop =="
  key meta_l-ret;  sleep 8;  shot desktop-terminal
  typetext "nova version";   sleep 3;  shot desktop-nova-version
  typetext "nova help";      sleep 3;  shot desktop-nova-help
  key meta_l-c;    sleep 5;  shot desktop-control-center
  key esc; sleep 1
  key meta_l-d;    sleep 5;  shot desktop-launcher
  key esc; sleep 2; shot desktop-final
fi

kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
ls -1 "$WORK"/*.png 2>/dev/null || echo "No screenshots were taken"
exit 0

#!/usr/bin/env bash
# Unattended install test: boot the ISO the normal way under UEFI (OVMF, El Torito), let it install onto a blank
# virtual disk, then boot the installed system and wait for a login prompt on the serial console.
# Usage: tools/ci-install-test.sh <iso> [edition] [version]
# Needs: qemu-system-x86, ovmf, python3, network access (pacstrap downloads packages).
set -euo pipefail

ISO="$(readlink -f "${1:?usage: ci-install-test.sh <iso> [edition] [version]}")"
ED="${2:-server}"
WORK="${WORK:-$PWD/install-test}"
mkdir -p "$WORK"; cd "$WORK"

first() { for f in "$@"; do [[ -f "$f" ]] && { echo "$f"; return 0; }; done; return 1; }
CODE="$(first /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/ovmf/OVMF_CODE.fd /usr/share/edk2/x64/OVMF_CODE.4m.fd)" || { echo "OVMF firmware not found (install ovmf)" >&2; exit 1; }
VARS_T="$(first /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd /usr/share/edk2/ovmf/OVMF_VARS.fd /usr/share/edk2/x64/OVMF_VARS.4m.fd)" || { echo "OVMF vars not found" >&2; exit 1; }
cp "$VARS_T" vars.fd
qemu-img create -f qcow2 disk.qcow2 20G >/dev/null

ACCEL=(-accel tcg); [[ -w /dev/kvm ]] && ACCEL=(-accel kvm -accel tcg)
COMMON=(-m 4G -smp 2 "${ACCEL[@]}" -display none -no-reboot -nic user,model=virtio-net-pci
        -drive if=pflash,format=raw,readonly=on,file="$CODE" -drive if=pflash,format=raw,file=vars.fd
        -drive file=disk.qcow2,format=qcow2,if=virtio)

# take a PNG screenshot of the virtual screen through the QEMU monitor (useful to see why a boot is stuck)
shot() {
  python3 - "$WORK/mon.sock" "$WORK/$1.png" <<'PY' || true
import socket, sys, time
s = socket.socket(socket.AF_UNIX); s.settimeout(5); s.connect(sys.argv[1]); time.sleep(0.5)
try: s.recv(4096)
except Exception: pass
s.send(("screendump %s -f png\n" % sys.argv[2]).encode()); time.sleep(2)
PY
}

echo "== Phase 1: unattended install of the $ED edition (normal UEFI boot of the ISO) =="
: > install.log
timeout 3300 qemu-system-x86_64 "${COMMON[@]}" -boot order=d,menu=off -cdrom "$ISO" \
  -smbios "type=11,value=io.systemd.credential:nova.autoinstall=$ED" \
  -monitor "unix:$WORK/mon.sock,server,nowait" -serial file:install.log &
QPID=$!
RESULT=""; LAST=0; IDLE=0
for i in $(seq 1 330); do
  if grep -q "NOVA-INSTALL-OK" install.log 2>/dev/null; then RESULT=ok; break; fi
  if grep -q "NOVA-INSTALL-FAILED" install.log 2>/dev/null; then RESULT=failed; break; fi
  kill -0 "$QPID" 2>/dev/null || { RESULT=exited; break; }
  SZ=$(stat -c %s install.log); if [[ "$SZ" == "$LAST" ]]; then IDLE=$((IDLE+1)); else IDLE=0; LAST="$SZ"; fi
  # nothing printed for 15 minutes (the live system boots in 1-3 minutes, the install keeps printing)
  if [[ $IDLE -ge 90 ]]; then RESULT="no output for 15 minutes (autoinstall never started?)"; break; fi
  sleep 10
done
if [[ "$RESULT" != ok ]]; then
  echo "INSTALL FAILED ($RESULT). Serial log (last lines):"; tail -n 80 install.log || true
  shot install-failed; kill "$QPID" 2>/dev/null || true; exit 1
fi
for i in $(seq 1 30); do kill -0 "$QPID" 2>/dev/null || break; sleep 5; done
kill "$QPID" 2>/dev/null || true
echo "Install finished."

echo "== Phase 2: boot the installed system =="
: > boot.log
timeout 900 qemu-system-x86_64 "${COMMON[@]}" -monitor "unix:$WORK/mon.sock,server,nowait" -serial file:boot.log &
QPID=$!
for i in $(seq 1 90); do
  if grep -q "login:" boot.log 2>/dev/null; then
    shot installed-login
    kill "$QPID" 2>/dev/null || true
    grep -q "NovaOS" boot.log && echo "BOOT OK: installed system reached a NovaOS login prompt." || echo "BOOT OK (login prompt reached, NovaOS banner not seen)."
    exit 0
  fi
  sleep 10
done
echo "No login prompt from the installed system within 15 minutes. Serial log (last lines):"; tail -n 80 boot.log || true
shot boot-failed; kill "$QPID" 2>/dev/null || true; exit 1

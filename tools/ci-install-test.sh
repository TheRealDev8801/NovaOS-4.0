#!/usr/bin/env bash
# Unattended install test: boot the ISO under UEFI, let it install onto a blank virtual disk,
# then boot the installed system and wait for a login prompt on the serial console.
# Usage: tools/ci-install-test.sh <iso> [edition] [version]
# Needs: qemu-system-x86, ovmf, xorriso (osirrox), network access (pacstrap downloads packages).
set -euo pipefail

ISO="$(readlink -f "${1:?usage: ci-install-test.sh <iso> [edition] [version]}")"
ED="${2:-server}"
VER="${3:-4.0}"
WORK="${WORK:-$PWD/install-test}"
LABEL="NOVAOS_${VER//./_}"
mkdir -p "$WORK"; cd "$WORK"

first() { for f in "$@"; do [[ -f "$f" ]] && { echo "$f"; return 0; }; done; return 1; }
CODE="$(first /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/ovmf/OVMF_CODE.fd /usr/share/edk2/x64/OVMF_CODE.4m.fd)" || { echo "OVMF firmware not found (install ovmf)" >&2; exit 1; }
VARS_T="$(first /usr/share/OVMF/OVMF_VARS_4M.fd /usr/share/OVMF/OVMF_VARS.fd /usr/share/edk2/ovmf/OVMF_VARS.fd /usr/share/edk2/x64/OVMF_VARS.4m.fd)" || { echo "OVMF vars not found" >&2; exit 1; }
cp "$VARS_T" vars.fd
qemu-img create -f qcow2 disk.qcow2 20G >/dev/null

osirrox -indev "$ISO" -extract /arch/boot/x86_64/vmlinuz-linux vmlinuz
osirrox -indev "$ISO" -extract /arch/boot/x86_64/initramfs-linux.img initramfs.img

ACCEL=(-accel tcg); [[ -w /dev/kvm ]] && ACCEL=(-accel kvm -accel tcg)
COMMON=(-m 4G -smp 2 "${ACCEL[@]}" -display none -no-reboot -nic user,model=virtio-net-pci
        -drive if=pflash,format=raw,readonly=on,file="$CODE" -drive if=pflash,format=raw,file=vars.fd
        -drive file=disk.qcow2,format=qcow2,if=virtio)

echo "== Phase 1: unattended install of the $ED edition =="
: > install.log
timeout 3300 qemu-system-x86_64 "${COMMON[@]}" -cdrom "$ISO" -kernel vmlinuz -initrd initramfs.img \
  -append "archisobasedir=arch archisolabel=$LABEL console=ttyS0 nova.autoinstall=$ED" -serial file:install.log &
QPID=$!
RESULT=""
for i in $(seq 1 330); do
  if grep -q "NOVA-INSTALL-OK" install.log 2>/dev/null; then RESULT=ok; break; fi
  if grep -q "NOVA-INSTALL-FAILED" install.log 2>/dev/null; then RESULT=failed; break; fi
  kill -0 "$QPID" 2>/dev/null || { RESULT=exited; break; }
  sleep 10
done
if [[ "$RESULT" != ok ]]; then echo "INSTALL FAILED ($RESULT). Last lines:"; tail -n 80 install.log; kill "$QPID" 2>/dev/null || true; exit 1; fi
for i in $(seq 1 30); do kill -0 "$QPID" 2>/dev/null || break; sleep 5; done
kill "$QPID" 2>/dev/null || true
echo "Install finished."

echo "== Phase 2: boot the installed system =="
: > boot.log
timeout 900 qemu-system-x86_64 "${COMMON[@]}" -serial file:boot.log &
QPID=$!
for i in $(seq 1 90); do
  if grep -q "login:" boot.log 2>/dev/null; then
    kill "$QPID" 2>/dev/null || true
    grep -q "NovaOS" boot.log && echo "BOOT OK: installed system reached a NovaOS login prompt." || echo "BOOT OK (login prompt reached, NovaOS banner not seen)."
    exit 0
  fi
  sleep 10
done
echo "No login prompt from the installed system within 15 minutes. Last lines:"; tail -n 80 boot.log; kill "$QPID" 2>/dev/null || true; exit 1

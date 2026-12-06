#!/usr/bin/env bash
# Boot a NovaOS image in QEMU.
#   tools/run-qemu.sh x86 novaos-desktop-4.0-x86_64.iso [gtk|vnc|serial]
#   tools/run-qemu.sh arm novaos-desktop-4.0-aarch64.img [gtk|vnc|serial]
#   tools/run-qemu.sh arm-iso novaos-desktop-4.0-aarch64.iso [gtk|vnc|serial]
# Modes: gtk = window (default), vnc = headless, connect a VNC viewer to localhost:5901,
#        serial = text console in this terminal (best for the server edition and for phones/Termux).
set -euo pipefail

ARCH="${1:?usage: run-qemu.sh <x86|arm|arm-iso> <file> [gtk|vnc|serial]}"
FILE="${2:?missing image/iso file}"
MODE="${3:-gtk}"
MEM="${MEM:-3G}"
CPUS="${CPUS:-2}"

case "$MODE" in
  gtk)    DISPLAY_ARGS=(-display gtk) ;;
  vnc)    DISPLAY_ARGS=(-vnc :1) ; echo "VNC: connect a viewer to localhost:5901" ;;
  serial) DISPLAY_ARGS=(-nographic) ;;
  *) echo "unknown mode: $MODE" >&2; exit 1 ;;
esac

ACCEL=(-accel tcg)
[[ -e /dev/kvm ]] && ACCEL=(-accel kvm -accel tcg)

case "$ARCH" in
  x86)
    exec qemu-system-x86_64 -m "$MEM" -smp "$CPUS" "${ACCEL[@]}" -cpu max \
      -device virtio-vga -device qemu-xhci -device usb-kbd -device usb-tablet \
      -nic user,model=virtio-net-pci \
      -cdrom "$FILE" -boot d "${DISPLAY_ARGS[@]}"
    ;;
  arm|arm-iso)
    FW=""
    for f in /usr/share/AAVMF/AAVMF_CODE.fd /usr/share/edk2/aarch64/QEMU_EFI.fd /usr/share/qemu-efi-aarch64/QEMU_EFI.fd \
             /usr/share/qemu/edk2-aarch64-code.fd /opt/homebrew/share/qemu/edk2-aarch64-code.fd; do
      [[ -f $f ]] && { FW="$f"; break; }
    done
    [[ -n "$FW" ]] || { echo "No aarch64 UEFI firmware found. Install edk2 (Arch: edk2-aarch64, Debian/Ubuntu: qemu-efi-aarch64)." >&2; exit 1; }
    if [[ "$ARCH" == arm-iso ]]; then
      DRIVE=(-device virtio-scsi-pci -drive file="$FILE",if=none,id=cd0,media=cdrom,format=raw,readonly=on -device scsi-cd,drive=cd0)
    else
      DRIVE=(-drive file="$FILE",format=raw,if=virtio)
    fi
    exec qemu-system-aarch64 -M virt -cpu max -m "$MEM" -smp "$CPUS" -accel tcg -bios "$FW" \
      -device virtio-gpu-pci -device qemu-xhci -device usb-kbd -device usb-tablet \
      -nic user,model=virtio-net-pci \
      "${DRIVE[@]}" "${DISPLAY_ARGS[@]}"
    ;;
  *) echo "unknown arch: $ARCH (use x86, arm or arm-iso)" >&2; exit 1 ;;
esac

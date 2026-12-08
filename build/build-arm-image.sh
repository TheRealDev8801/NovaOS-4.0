#!/usr/bin/env bash
# EXPERIMENTAL: build a NovaOS ARM64 (aarch64) UEFI disk image (img) or live/installer ISO (iso) from Arch Linux ARM.
# Usage: sudo build/build-arm-image.sh <desktop|server> [version] [img|iso]
# Needs: ARM emulation (qemu-user-static, or binfmt registered by docker/setup-qemu-action) + libarchive-tools gdisk dosfstools e2fsprogs xz-utils curl
#        and for the ISO: squashfs-tools xorriso mtools
# Test login of the image: nova / nova  (change it! this image is meant for testing).
set -euo pipefail
echo "== NovaOS ARM build script r9 (img + iso, EFI boot image sized to fit) =="

ED="${1:?usage: build-arm-image.sh <desktop|server> [version]}"
VER="${2:-4.0}"
FORMAT="${3:-img}"
case "$FORMAT" in img|iso) ;; *) echo "format must be img or iso" >&2; exit 1 ;; esac
ISOLABEL="NOVAOS_${VER//./_}_ARM"
case "$ED" in
  desktop|server) ;;
  gaming) echo "The gaming edition is x86_64 only (Steam has no ARM build)." >&2; exit 1 ;;
  *) echo "unknown edition: $ED" >&2; exit 1 ;;
esac
[[ $EUID -eq 0 ]] || { echo "run as root (sudo)" >&2; exit 1; }

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
WORK="${WORK:-/tmp/nova-arm}"
OUT="${OUT:-$ROOT/out}"
IMG="$WORK/novaos-$ED-$VER-aarch64.img"
MNT="$WORK/mnt"
URL="${ALARM_URL:-http://os.archlinuxarm.org/os/ArchLinuxARM-aarch64-latest.tar.gz}"

for c in losetup sgdisk mkfs.vfat mkfs.ext4 bsdtar xz curl partprobe; do
  command -v "$c" >/dev/null || { echo "missing tool: $c" >&2; exit 1; }
done
QEMU_STATIC=""
if [[ -x /usr/bin/qemu-aarch64-static ]]; then
  QEMU_STATIC=/usr/bin/qemu-aarch64-static
elif [[ ! -e /proc/sys/fs/binfmt_misc/qemu-aarch64 ]]; then
  echo "ARM emulation is not set up: install qemu-user-static, or register binfmt (docker/setup-qemu-action does it in CI)" >&2; exit 1
fi

mkdir -p "$WORK" "$OUT" "$MNT"
[[ -f "$WORK/alarm.tar.gz" ]] || curl -fL "$URL" -o "$WORK/alarm.tar.gz"

rm -f "$IMG"; truncate -s "${IMG_SIZE:-10G}" "$IMG"
LOOP="$(losetup --find --show -P "$IMG")"
cleanup() {
  set +e
  umount -R "$MNT/dev" "$MNT/sys" "$MNT/proc" 2>/dev/null
  umount -R "$MNT" 2>/dev/null
  losetup -d "$LOOP" 2>/dev/null
}
trap cleanup EXIT

echo "== Partitioning =="
sgdisk --zap-all "$LOOP"
sgdisk -n1:0:+512M -t1:ef00 -c1:EFI -n2:0:0 -t2:8300 -c2:NOVAROOT "$LOOP"
partprobe "$LOOP"; sleep 2
mkfs.vfat -F32 -n NOVAEFI "${LOOP}p1"
mkfs.ext4 -F -L NOVAROOT -E root_owner=0:0 "${LOOP}p2"
mount "${LOOP}p2" "$MNT"; mkdir -p "$MNT/boot/efi"; mount "${LOOP}p1" "$MNT/boot/efi"

echo "== Extracting Arch Linux ARM =="
bsdtar -xpf "$WORK/alarm.tar.gz" -C "$MNT"
chown root:root "$MNT"; chmod 755 "$MNT"
echo "root directory of the image: owner $(stat -c '%u:%g' "$MNT"), mode $(stat -c '%a' "$MNT")  (must be 0:0, 755)"

echo "== NovaOS overlay =="
cp -a "$HERE/overlay/common/." "$MNT/"
mkdir -p "$MNT/usr/local/share/nova"; cp -a "$HERE/packages" "$MNT/usr/local/share/nova/packages"
echo "$ED" > "$MNT/etc/nova-edition"
sed -i "s/@VERSION@/$VER/g" "$MNT/etc/os-release" "$MNT/etc/issue"
{ cat "$HERE/packages/install/base.txt" "$HERE/packages/install/$ED.txt"; } \
  | grep -Ev '^\s*(#|$)' | grep -vx -e linux -e linux-headers -e linux-firmware | sort -u > "$MNT/root/want.txt"

echo "== Chroot (through qemu-user, this is slow) =="
[[ -n "$QEMU_STATIC" ]] && cp "$QEMU_STATIC" "$MNT/usr/bin/"
mount -t proc proc "$MNT/proc"; mount --rbind /sys "$MNT/sys"; mount --rbind /dev "$MNT/dev"
cp --remove-destination /etc/resolv.conf "$MNT/etc/resolv.conf"
mkdir -p "$WORK/pkgcache" "$MNT/var/cache/pacman/pkg"
mount --bind "$WORK/pkgcache" "$MNT/var/cache/pacman/pkg"

cat > "$MNT/root/arm-post.sh" <<'POST'
set -e
# qemu-user cannot emulate Landlock, which pacman's download sandbox needs: turn the sandbox off for the build only
sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
PMF=""; pacman --help 2>&1 | grep -q -- --disable-sandbox && PMF="--disable-sandbox"
echo "pacman sandbox flags: ${PMF:-none (config option only)}"
pacman-key --init
pacman-key --populate archlinuxarm
pacman $PMF -Syu --noconfirm
pacman -Slq | sort > /root/all.txt
comm -12 /root/want.txt /root/all.txt > /root/ok.txt
echo "Not available on ARM, skipped: $(comm -23 /root/want.txt /root/all.txt | tr '\n' ' ')"
xargs -a /root/ok.txt pacman $PMF -S --needed --noconfirm grub efibootmgr
ln -sf /usr/share/zoneinfo/UTC /etc/localtime
useradd -m -G wheel -s /bin/bash nova
printf 'nova:nova\nroot:nova\n' | chpasswd
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel; chmod 440 /etc/sudoers.d/10-wheel
echo nova > /etc/hostname
if pacman -Q plymouth >/dev/null 2>&1; then
  plymouth-set-default-theme nova || true
  sed -i 's/^HOOKS=(base udev /HOOKS=(base udev plymouth /' /etc/mkinitcpio.conf
fi
mkinitcpio -P
if [[ "$FORMAT" == iso ]]; then
  # Live ISO: an archiso-style initramfs that finds airootfs.sfs on the CD, and a standalone GRUB EFI binary
  pacman $PMF -S --needed --noconfirm mkinitcpio-archiso grub
  KVER="$(ls /usr/lib/modules | head -1)"
  cat > /etc/mkinitcpio-archiso.conf <<'MKCONF'
# no "memdisk" hook: it is BIOS/syslinux only and needs the phram module and memdiskfind (not on ARM)
MODULES=(loop squashfs overlay)
BINARIES=()
FILES=()
HOOKS=(base udev modconf kms archiso archiso_loop_mnt block filesystems keyboard)
MKCONF
  mkinitcpio -c /etc/mkinitcpio-archiso.conf -k "$KVER" -g /boot/initramfs-archiso.img
  KERN="$(ls /boot/Image /boot/vmlinuz-* 2>/dev/null | head -1)"
  cp "$KERN" /boot/nova-kernel
  cat > /root/grub-iso.cfg <<GRUBISO
set timeout=5
search --no-floppy --set=root --label $ISOLABEL
menuentry "NovaOS $(. /etc/os-release; echo "$VERSION") live" {
  linux /arch/boot/aarch64/Image archisobasedir=arch archisolabel=$ISOLABEL console=ttyAMA0,115200 console=tty0 quiet splash
  initrd /arch/boot/aarch64/initramfs-archiso.img
}
menuentry "NovaOS live (verbose)" {
  linux /arch/boot/aarch64/Image archisobasedir=arch archisolabel=$ISOLABEL console=ttyAMA0,115200 console=tty0
  initrd /arch/boot/aarch64/initramfs-archiso.img
}
GRUBISO
  grub-mkstandalone -O arm64-efi -o /root/BOOTAA64.EFI --modules="part_gpt part_msdos fat iso9660 normal linux search search_label echo configfile all_video" "boot/grub/grub.cfg=/root/grub-iso.cfg"
  # live session: autologin as root on tty1, desktop starts from .bash_profile, no fstab from the build disk
  mkdir -p /etc/systemd/system/getty@tty1.service.d
  cat > /etc/systemd/system/getty@tty1.service.d/autologin.conf <<'AUTO'
[Service]
ExecStart=
ExecStart=-/sbin/agetty -o '-p -f -- \\u' --noclear --autologin root %I $TERM
AUTO
  [[ "$(cat /etc/nova-edition)" == "server" ]] || cp /etc/skel/.bash_profile /root/.bash_profile
  : > /etc/fstab
else
# GRUB (UEFI, removable path so QEMU/firmware finds it) with an explicit menu entry
grub-install --target=arm64-efi --efi-directory=/boot/efi --bootloader-id=NovaOS --removable
KERN="$(ls /boot/Image /boot/vmlinuz-* 2>/dev/null | head -1)"
INITRD="$(ls /boot/initramfs-linux*.img 2>/dev/null | grep -v fallback | head -1)"
mkdir -p /boot/grub
cat > /boot/grub/grub.cfg <<GRUBCFG
set timeout=3
menuentry "NovaOS $(. /etc/os-release; echo "$VERSION")" {
  search --no-floppy --label --set=root NOVAROOT
  linux $KERN root=LABEL=NOVAROOT rw console=ttyAMA0,115200 console=tty0 splash
  initrd $INITRD
}
GRUBCFG
cp /boot/grub/grub.cfg /boot/efi/EFI/BOOT/grub.cfg 2>/dev/null || true
fi
systemctl disable systemd-networkd systemd-resolved 2>/dev/null || true
systemctl enable NetworkManager sshd
if [[ "$(cat /etc/nova-edition)" == "server" ]]; then
  systemctl enable docker cockpit.socket fail2ban nova-firewall-setup.service || true
else
  systemctl enable bluetooth || true
fi
sed -i '/^DisableSandbox$/d' /etc/pacman.conf
rm -f /root/want.txt /root/all.txt /root/ok.txt /root/arm-post.sh
POST
chroot "$MNT" /usr/bin/env FORMAT="$FORMAT" ISOLABEL="$ISOLABEL" bash /root/arm-post.sh

umount "$MNT/var/cache/pacman/pkg" 2>/dev/null || true
chown root:root "$MNT"; chmod 755 "$MNT"
rm -f "$MNT/usr/bin/qemu-aarch64-static"

if [[ "$FORMAT" == iso ]]; then
  echo "== Building the ARM64 live ISO =="
  for t in dev sys proc; do umount -R -l "$MNT/$t" 2>/dev/null || true; done
  sleep 2
  for t in dev sys proc; do
    if mountpoint -q "$MNT/$t"; then echo "ERROR: $MNT/$t is still mounted; refusing to pack the host's files into the ISO" >&2; exit 1; fi
  done
  for t in mksquashfs xorriso mkfs.vfat mcopy mmd; do
    command -v "$t" >/dev/null || { echo "missing tool: $t (apt: squashfs-tools xorriso mtools dosfstools)" >&2; exit 1; }
  done
  ISODIR="$WORK/isoroot"; rm -rf "$ISODIR"
  mkdir -p "$ISODIR/arch/aarch64" "$ISODIR/arch/boot/aarch64" "$ISODIR/EFI"
  cp "$MNT/boot/nova-kernel" "$ISODIR/arch/boot/aarch64/Image"
  cp "$MNT/boot/initramfs-archiso.img" "$ISODIR/arch/boot/aarch64/initramfs-archiso.img"
  cp "$MNT/root/BOOTAA64.EFI" "$WORK/BOOTAA64.EFI"
  rm -f "$MNT/root/BOOTAA64.EFI" "$MNT/root/grub-iso.cfg"
  mksquashfs "$MNT" "$ISODIR/arch/aarch64/airootfs.sfs" -comp xz -b 1M -noappend -wildcards -e 'boot/*' 'var/cache/pacman/pkg/*' 'tmp/*' 'proc/*' 'sys/*' 'dev/*' 'run/*'
  df -h "$WORK" | tail -n 1
  EFISZ="$(stat -c %s "$WORK/BOOTAA64.EFI")"; EFIMB=$(( EFISZ / 1048576 + 8 )); (( EFIMB < 36 )) && EFIMB=36
  echo "GRUB EFI binary: $(( EFISZ / 1024 )) KiB, EFI boot image: ${EFIMB} MiB"
  truncate -s "${EFIMB}M" "$WORK/efiboot.img"; mkfs.vfat -F 32 -s 1 -n NOVAEFI "$WORK/efiboot.img" >/dev/null
  mmd -i "$WORK/efiboot.img" ::EFI ::EFI/BOOT
  mcopy -i "$WORK/efiboot.img" "$WORK/BOOTAA64.EFI" ::EFI/BOOT/BOOTAA64.EFI
  cp "$WORK/efiboot.img" "$ISODIR/EFI/efiboot.img"
  OUTISO="$OUT/novaos-$ED-$VER-aarch64.iso"
  xorriso -as mkisofs -iso-level 3 -full-iso9660-filenames -joliet -joliet-long -rational-rock \
    -volid "$ISOLABEL" -appid "NovaOS live" -publisher "NovaOS" \
    -eltorito-alt-boot -e EFI/efiboot.img -no-emul-boot -isohybrid-gpt-basdat \
    -output "$OUTISO" "$ISODIR"
  sync; cleanup; trap - EXIT
  ( cd "$OUT" && sha256sum "$(basename "$OUTISO")" > "$(basename "$OUTISO").sha256" )
  echo "Done: $OUTISO   (boot it with: tools/run-qemu.sh arm-iso $OUTISO)"
  exit 0
fi

fstrim -v "$MNT" 2>/dev/null || true
sync; cleanup; trap - EXIT
echo "== Compressing =="
xz -T0 -6 -f "$IMG"
mv "$IMG.xz" "$OUT/"
( cd "$OUT" && sha256sum "$(basename "$IMG").xz" > "$(basename "$IMG").xz.sha256" )
echo "Done: $OUT/$(basename "$IMG").xz   (xz -d it, then: tools/run-qemu.sh arm <file>.img)"

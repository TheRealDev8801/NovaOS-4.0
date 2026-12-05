#!/usr/bin/env bash
# EXPERIMENTAL: build a NovaOS ARM64 (aarch64) UEFI disk image from Arch Linux ARM.
# Usage: sudo build/build-arm-image.sh <desktop|server> [version]
# Needs: ARM emulation (qemu-user-static, or binfmt registered by docker/setup-qemu-action) + libarchive-tools gdisk dosfstools e2fsprogs xz-utils curl
# Test login of the image: nova / nova  (change it! this image is meant for testing).
set -euo pipefail
echo "== NovaOS ARM build script r3 (pacman sandbox disabled in chroot) =="

ED="${1:?usage: build-arm-image.sh <desktop|server> [version]}"
VER="${2:-4.0}"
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

rm -f "$IMG"; truncate -s 6G "$IMG"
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
mkfs.ext4 -F -L NOVAROOT "${LOOP}p2"
mount "${LOOP}p2" "$MNT"; mkdir -p "$MNT/boot/efi"; mount "${LOOP}p1" "$MNT/boot/efi"

echo "== Extracting Arch Linux ARM =="
bsdtar -xpf "$WORK/alarm.tar.gz" -C "$MNT"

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
chroot "$MNT" /usr/bin/env bash /root/arm-post.sh

rm -f "$MNT/usr/bin/qemu-aarch64-static"
sync; cleanup; trap - EXIT
echo "== Compressing =="
xz -T0 -6 -f "$IMG"
mv "$IMG.xz" "$OUT/"
( cd "$OUT" && sha256sum "$(basename "$IMG").xz" > "$(basename "$IMG").xz.sha256" )
echo "Done: $OUT/$(basename "$IMG").xz   (xz -d it, then: tools/run-qemu.sh arm <file>.img)"

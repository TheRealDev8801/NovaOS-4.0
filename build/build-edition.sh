#!/usr/bin/env bash
# Build one NovaOS ISO with archiso.
# Usage: build/build-edition.sh <desktop|gaming|server> [version]
# Run on Arch Linux (or in the archlinux container) as root, with `archiso` installed.
set -euo pipefail

ED="${1:?usage: build-edition.sh <desktop|gaming|server> [version]}"
VER="${2:-5.0}"
case "$ED" in desktop|gaming|server) ;; *) echo "unknown edition: $ED" >&2; exit 1 ;; esac

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(dirname "$HERE")"
WORK="${WORK:-/tmp/nova-work}"
OUT="${OUT:-$ROOT/out}"
PROFILE="$WORK/profile-$ED"
LABEL="NOVAOS_${VER//./_}"

RELENG="${ARCHISO_RELENG:-/usr/share/archiso/configs/releng}"
[[ -d "$RELENG" ]] || { echo "archiso is not installed" >&2; exit 1; }
rm -rf "$PROFILE" "$WORK/work-$ED"
mkdir -p "$WORK" "$OUT"
cp -r "$RELENG" "$PROFILE"

# live packages = releng + common + edition (gaming uses the desktop live session)
LIVE=("$HERE/packages/live/common.txt")
case "$ED" in gaming) LIVE+=("$HERE/packages/live/desktop.txt") ;; *) LIVE+=("$HERE/packages/live/$ED.txt") ;; esac
{ cat "$PROFILE/packages.x86_64"; cat "${LIVE[@]}"; } | grep -Ev '^\s*(#|$)' | sort -u > "$PROFILE/packages.x86_64.new"
mv "$PROFILE/packages.x86_64.new" "$PROFILE/packages.x86_64"

cp "$HERE/pacman.conf" "$PROFILE/pacman.conf"
cp -a "$HERE/overlay/common/." "$PROFILE/airootfs/"
# The live session runs as root: give root the same desktop configs that new users get from /etc/skel
mkdir -p "$PROFILE/airootfs/root"
cp -a "$HERE/overlay/common/etc/skel/.config" "$PROFILE/airootfs/root/"
mkdir -p "$PROFILE/airootfs/usr/local/share/nova"
cp -a "$HERE/packages" "$PROFILE/airootfs/usr/local/share/nova/packages"
echo "$ED" > "$PROFILE/airootfs/etc/nova-edition"
# Live ISO: keep systemd-nsresourced (rootless-container helper) from hanging the boot in emulators
mkdir -p "$PROFILE/airootfs/etc/systemd/system"
for u in systemd-nsresourced.service systemd-nsresourced.socket; do ln -sf /dev/null "$PROFILE/airootfs/etc/systemd/system/$u"; done

# Unattended-install unit (does nothing unless "nova.autoinstall" is on the kernel command line)
mkdir -p "$PROFILE/airootfs/etc/systemd/system/multi-user.target.wants"
ln -sf /etc/systemd/system/nova-autoinstall.service "$PROFILE/airootfs/etc/systemd/system/multi-user.target.wants/nova-autoinstall.service"

# Boot splash in the live ISO too: Plymouth in the initramfs + "quiet splash" on the boot lines
mkdir -p "$PROFILE/airootfs/etc/plymouth"
printf '[Daemon]\nTheme=nova\nShowDelay=0\n' > "$PROFILE/airootfs/etc/plymouth/plymouthd.conf"
if [[ -f "$PROFILE/airootfs/etc/mkinitcpio.conf.d/archiso.conf" ]]; then
  sed -i 's/^HOOKS=(base udev /HOOKS=(base udev plymouth /' "$PROFILE/airootfs/etc/mkinitcpio.conf.d/archiso.conf"
fi
for d in syslinux efiboot grub; do
  [[ -d "$PROFILE/$d" ]] && find "$PROFILE/$d" -type f \( -name '*.cfg' -o -name '*.conf' \) -exec sed -i 's/archisosearchuuid=%ARCHISO_UUID%/& quiet splash/' {} +
done
sed -i "s/@VERSION@/$VER/g" "$PROFILE/airootfs/etc/os-release" "$PROFILE/airootfs/etc/issue"

sed -i -E \
  -e "s|^iso_name=.*|iso_name=\"novaos-$ED\"|" \
  -e "s|^iso_label=.*|iso_label=\"$LABEL\"|" \
  -e "s|^iso_publisher=.*|iso_publisher=\"NovaOS <https://novaos.aibotv2-hosting.biz>\"|" \
  -e "s|^iso_application=.*|iso_application=\"NovaOS $ED live and installer\"|" \
  -e "s|^iso_version=.*|iso_version=\"$VER\"|" "$PROFILE/profiledef.sh"
cat >> "$PROFILE/profiledef.sh" <<PERMS
file_permissions+=(
  ["/usr/local/bin/nova"]="0:0:755"
  ["/usr/local/bin/nova-install"]="0:0:755"
  ["/usr/local/bin/nova-drivers"]="0:0:755"
  ["/usr/local/bin/nova-session"]="0:0:755"
  ["/usr/local/bin/nova-startup"]="0:0:755"
  ["/usr/local/bin/nova-menu"]="0:0:755"
  ["/usr/local/bin/nova-control"]="0:0:755"
  ["/usr/local/bin/nova-welcome"]="0:0:755"
  ["/usr/local/bin/nova-autoinstall"]="0:0:755"
  ["/usr/local/bin/nova-settings"]="0:0:755"
  ["/usr/local/bin/nova-greeter"]="0:0:755"
)
PERMS

mkarchiso -v -w "$WORK/work-$ED" -o "$OUT" "$PROFILE"
( cd "$OUT" && sha256sum "novaos-$ED-$VER-x86_64.iso" > "novaos-$ED-$VER-x86_64.iso.sha256" )
echo "Done: $OUT/novaos-$ED-$VER-x86_64.iso"

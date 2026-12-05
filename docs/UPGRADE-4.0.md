# NovaOS 4.0 upgrade bundle

Drop this folder's contents into the root of the NovaOS repo (`build/`, `.github/`, `docs/`).
It sits next to your existing `releng/`, `packages/`, `branding/` and `website/` folders and does not touch them.

## What is in it

| Piece | Where | What it does |
|---|---|---|
| ISO build | `build/build-edition.sh` | Builds one ISO (`desktop`, `gaming`, `server`) with archiso, on top of the official releng profile |
| CI | `.github/workflows/build-iso.yml` | Builds the ISOs in an Arch container, boots each one in QEMU, publishes a release on `v*` tags. Run it by hand from the GitHub mobile app (Actions > Build NovaOS ISO > Run workflow) |
| `nova` | `build/overlay/common/usr/local/bin/nova` | install / remove / update / search / snapshot / rollback / drivers / doctor over pacman + snapper |
| Installer | `.../nova-install` | Text installer: GPT + UEFI, Btrfs subvolumes, optional LUKS2, snapper, GRUB with snapshot entries, Plymouth boot animation |
| Drivers | `.../nova-drivers` | Detects Intel / AMD / NVIDIA and installs the matching stack (lib32 on the gaming edition) |
| Desktop session | `.../nova-session`, `nova-startup`, `etc/skel/.config/hypr/*` | **Hyprland** session (blur, rounded corners, animations) + waybar + foot + fuzzel + mako + hyprlock/hypridle, navy/cyan theme. Falls back to labwc if Hyprland cannot start (VM without 3D) |
| Nova shell (v0) | `.../nova-menu`, `nova-control`, `nova-welcome` | Power menu (Super+X), control center (Super+C or the NovaOS bar button: network, Bluetooth, sound, brightness, updates, snapshots, drivers, health) and a first-run Welcome guide. Built on fuzzel + terminal tools, so no GUI toolkit yet |
| Identity | `etc/os-release`, `etc/issue` | `NAME="NovaOS"`, `ID=novaos`, `ID_LIKE=arch`, version 4.0 |
| Boot animation | `usr/share/plymouth/themes/nova` | The Plymouth theme, installed by `nova-install` |
| Editions | `build/packages/` | Package lists: live ISO (small) and installed system (full) per edition |
| Server | `packages/install/server.txt`, `nova-firewall-setup.service` | Docker, Podman, Buildah, Cockpit web dashboard, fail2ban, ufw with sane defaults |

## Honest status

Nothing here could be run end to end in the environment where it was written (no Arch, no network, no virtual machine). What was checked: shell syntax of every script, the workflow YAML, and the profile rewrite logic against a releng-style `profiledef.sh`.

- **Likely needs small fixes on first real run:** `build-edition.sh` (archiso details change between versions), the QEMU smoke test, `nova-install` (partitioning, LUKS and GRUB are the usual places for surprises).
- **Test `nova-install` only in a VM.** It erases the disk you choose.
- **Rollback is file-level** (`snapper undochange`) plus GRUB snapshot entries. It is not a true atomic, image-based update system.
- **Not started:** `nova-comp` (your own compositor; the session uses Hyprland until it exists, and the "own compositor" story should be reworded accordingly), a graphical Nova shell (the current menus are v0, text-driven), a graphical installer, a Store GUI, the theme engine, the phone companion app, a hosted and signed `[nova]` repository.

## Decision to make: the base

With Arch repos, NovaOS is an Arch-based distribution with its own desktop, installer, tools and (later) repo. That is a legitimate and much faster path. It does mean the claims "no Arch, no fork, no base distro" in the teaser are no longer accurate. Either change the wording ("built on Arch, finished by hand") or commit to the long road of a real from-scratch base.

## First steps

1. Copy the folders into the repo and push.
2. GitHub > Actions > Build NovaOS ISO > Run workflow (edition `server` is the smallest; start there).
3. Fix whatever the first run complains about, then boot the ISO in a VM and try `nova-install`.

## QEMU and ARM64

- **Run an image:** `tools/run-qemu.sh x86 novaos-desktop-4.0-x86_64.iso` or `tools/run-qemu.sh arm novaos-desktop-4.0-aarch64.img`. Add `vnc` (connect a VNC viewer to localhost:5901) or `serial` (text console, best for Termux and the server edition) as a third argument.
- **ARM64 image:** `.github/workflows/build-arm-image.yml` (Actions > Build NovaOS ARM64 image) runs `build/build-arm-image.sh`. It starts from the **Arch Linux ARM** root filesystem, because archiso and the x86_64 Arch repos do not exist for ARM. Experimental: nothing was run here.
- **Limits on ARM:** no gaming edition (Steam has no ARM build), ext4 instead of Btrfs (so no snapshots or rollback yet), some packages may be missing from the ARM repos (the build prints which ones it skipped), and the test login is `nova` / `nova`.
- **Speed:** QEMU emulates the CPU unless the host has KVM and the same architecture, so expect it to be slow on a phone. Without 3D acceleration the session falls back to labwc instead of Hyprland.

## NovaOS Lite (no 3D needed)

`nova-session` picks the compositor automatically. With no GPU render node (typical in emulators such as Vectras VM or a plain QEMU display) it starts **NovaOS Lite**: labwc, a Wayland compositor, with the software pixman renderer. Hyprland itself needs OpenGL, so it is only used when a GPU is present, and Lite is also the fallback if Hyprland fails to start. Force Lite with the `nova.lite` kernel parameter (add it in the boot menu), the "NovaOS (Lite)" login entry, or `nova-session --lite`. Lite keeps the same bar, launcher, notifications, control center and theme colors, but has no blur or fancy animations. A text-only display (`-nographic`) still cannot show any desktop.

## Boot animation

The Plymouth theme is now set up in two places: the **installed system** (`nova-install` adds the hook and `quiet splash`) and the **live ISO** (`build-edition.sh` adds the Plymouth hook to the archiso initramfs and `quiet splash` to the boot entries). Plymouth needs a graphical console, so emulators with a plain text display may still show text. Press Esc during the splash to see the boot messages.

## Getting the NovaOS desktop

1. **Live:** write the Desktop ISO to a USB stick (Ventoy, Rufus or balenaEtcher) and boot it. The desktop starts by itself on tty1.
2. **Installed:** run `sudo nova-install`. After the first boot, log in on tty1 and the desktop starts automatically (`~/.bash_profile`). There is no graphical login screen yet.
3. **Existing Arch system:** `tools/install-nova-ui.sh` installs the packages, tools, session entries and theme configs without touching your existing configs.
4. Windows and macOS cannot run the NovaOS desktop natively. Use a virtual machine.

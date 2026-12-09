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

## The live desktop look

New wallpaper (aurora with NovaOS stars), a floating top bar and a bottom dock (Waybar), rounded and shadowed windows plus a navy/cyan window theme on NovaOS Lite (labwc), a translucent terminal, a themed launcher and notifications, dark GTK apps with Papirus icons and Inter + Nerd symbol fonts. The same files are copied to `/root/.config` on the live ISO (the live session runs as root) and to `/etc/skel` for installed users. Software rendering (no 3D) cannot do blur or smooth window animations: those need a GPU with Hyprland. To try Hyprland on software OpenGL anyway, add `nova.hypr` to the boot line (experimental, slow, falls back to Lite).

## Release builds

`build-iso.yml` starts when you click **Run workflow**, **publish a GitHub Release**, or push a tag named `v*` or starting with a digit (`v4.0.1`, `4.0`). The version in the ISO names comes from the tag (the leading `v` is removed), so `v4.0.1` gives `novaos-desktop-4.0.1-x86_64.iso`. A release that is saved only as a **draft** does not start anything: publish it. The ISOs are attached to the release automatically when the build succeeds (a failed QEMU smoke test does not block the upload, a failed build does).

## ARM64 releases

`build-arm-image.yml` now also starts when a GitHub Release is **published** (it builds the `server` and `desktop` images) and attaches the `.img.xz` and `.sha256` files to that release. It is a separate workflow from the ISO build, so an ARM failure never blocks the x86_64 ISOs. It does not start from a bare tag push (only from a published release or the manual button), to avoid two jobs creating the same release. Unzip with `xz -d`, then boot with `tools/run-qemu.sh arm <file>.img`.

## ARM64 ISO

`build/build-arm-image.sh <edition> <version> iso` builds a UEFI live/installer **ISO** for ARM64 (`novaos-<edition>-<version>-aarch64.iso`): the Arch Linux ARM root filesystem as a squashfs, an archiso-style initramfs (mkinitcpio-archiso) and a standalone GRUB EFI binary. Boot it with `tools/run-qemu.sh arm-iso <file>.iso`. The workflow input `format` picks `iso` (default, and what a release builds), `img` or `both`. The ISO is experimental and has never been run: expect fixes on the first try. ARM64 PCs, VMs and servers boot it through UEFI; phones and most single-board computers do not use ISOs.

## ARM64 disk space

The ARM64 build failed once with "Partition / too full" because the root filesystem of the 6 GB build image also held pacman's download cache. The build image is now 10 GB (`IMG_SIZE` changes it; it is a sparse file, so only used space is stored), the package cache lives on the host disk through a bind mount, and freed blocks are trimmed before compression. The decompressed `.img` is therefore 10 GB: keep that much free space before you `xz -d` it.

## ARM64 release contents

Publishing a release now builds, for each ARM64 edition (`server`, `desktop`), both the live/installer **ISO** and the ready-to-boot **IMG** (`.img.xz`), so a release carries up to four ARM64 files plus their `.sha256`. Run the workflow by hand and pick `iso` or `img` if you only want one: a full release run costs four emulated builds of roughly 15 to 40 minutes each.

## ARM64: root directory ownership (fixed in build script r8)

`mkfs.ext4` run under `sudo` gave the root directory of the image to the user who started sudo (uid 1001 on GitHub runners). Inside the image that uid is the `nova` user, so `/` belonged to `nova`, and systemd-tmpfiles refused to create files ("Detected unsafe path transition / (owned by 1001) -> /var"). The script now creates the filesystem with `-E root_owner=0:0` and runs `chown root:root` plus `chmod 755` on the root directory (and prints the result at the start of the build log). ARM64 images and ISOs built before r8 have this flaw: rebuild them.

## Unattended install test (4.6)

`tools/ci-install-test.sh <iso> <edition> <version>` boots the ISO under UEFI (OVMF) with `nova.autoinstall=<edition>` on the kernel command line. `nova-autoinstall.service` (live ISO only, inactive without that parameter) writes `/etc/nova-install.conf` and runs `nova-install` onto `/dev/vda`, prints `NOVA-INSTALL-OK` and powers off. The script then boots the installed disk and waits for a `login:` prompt on the serial console. The `install-test` job in `build-iso.yml` runs it for the server and desktop editions and keeps the serial logs as artifacts. It is informational: it does not block the release.

`nova-install` also takes its answers from `/etc/nova-install.conf` (`AUTO=1 DISK EDITION HOST NEWUSER PASS TZ_ LOCALE KEYMAP ENC LUKSPW EXTRA_CMDLINE`), asks for a keyboard layout (console and Hyprland `kb_layout`), and installs the removable-path GRUB loader as a fallback.

## Install test: how the ISO is booted (4.6 fix)

The first version booted the kernel directly (`-kernel`) and the live system could not find its CD by label (`/dev/disk/by-label/NOVAOS_4_6 device did not show up`), so both install tests timed out after 55 minutes. The test now boots the ISO the way a user does (UEFI, El Torito, systemd-boot) and triggers the install through an SMBIOS credential (`-smbios type=11,value=io.systemd.credential:nova.autoinstall=<edition>`), read by `nova-autoinstall.service`. It stops after 15 minutes without any serial output instead of waiting for the full timeout, and saves PNG screenshots of the virtual screen when something fails (artifact `install-test-<edition>-logs`).

## ARM64 ISO: EFI boot image size (build script r9)

`mcopy` printed "Disk full" because the 12 MiB EFI boot image was smaller than the standalone GRUB EFI binary. The image is now sized from the binary (at least 36 MiB, FAT32) and the build log prints both sizes and the free disk space.

## Testing the ISO on a GitHub VM

GitHub-hosted runners are ordinary virtual machines (4 CPUs, 16 GB RAM, usually with KVM) and have no GPU. Three jobs in `build-iso.yml` use QEMU on them:

- `smoke-test`: boots each ISO directly and waits for a login prompt.
- `install-test` (server, desktop): unattended install onto a blank virtual disk, then boots the installed system.
- `desktop-screenshots`: boots the desktop ISO under UEFI, waits for the session, presses Super+Enter (terminal), types `nova version` and `nova help`, opens the control center (Super+C) and the launcher (Super+D), and saves PNG screenshots (artifact `desktop-screenshots`). Without a GPU the session is NovaOS Lite, so there is no blur or animation: it shows the layout, wallpaper, bar, dock and theme, not Hyprland.

There is no interactive desktop on a runner. To poke around yourself, boot the ISO locally with `tools/run-qemu.sh`, or in a Codespace/VM with a VNC port.

## One trigger per release

`build-iso.yml` no longer starts from a bare tag push. Creating a release in the GitHub UI used to fire two runs (the tag push and the release event) in the same concurrency group, and one of them was cancelled with "Canceling since a higher priority waiting request ... exists". Only `release: published` and the manual **Run workflow** button start it now, so each release makes exactly one run. To build a tag without a release, use **Run workflow** and type the version.

## NovaOS 5.0 (new generation)

- **Graphical login.** Installed desktop and gaming systems enable `greetd` with the ReGreet greeter inside the `cage` kiosk compositor (`nova-greeter`), using the aurora wallpaper and the dark theme. It lists the NovaOS and NovaOS (Lite) sessions. Without a GPU render node it uses the software renderer. The live ISO still logs in as root by itself. Untested here: expect first-run fixes.
- **NovaOS Settings** (`nova-settings`, Super+comma, or "Settings app" in the control center): a GTK4 panel with Overview, Appearance (wallpaper, kept in `~/.config/nova/wallpaper`), Network and sound (nmtui, Bluetooth, volume, brightness), Keyboard (Hyprland now, NovaOS Lite at next login), Updates and safety (update, snapshot, rollback hints, health check, drivers) and About. First version; it has only been syntax-checked.
- **Boot logo** regenerated for 5.0 with `tools/make-boot-assets.py <version> <theme dir>`.
- **Version defaults** are 5.0 in the build scripts and workflows; `nova version` reports 5.0.
- Not done yet: the signed `[nova]` repository (so `nova update` can deliver NovaOS updates), a theme engine, a Store GUI.

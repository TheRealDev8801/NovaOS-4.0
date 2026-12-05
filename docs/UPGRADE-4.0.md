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

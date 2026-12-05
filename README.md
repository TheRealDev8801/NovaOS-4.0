# NovaOS 4.0

**A fast, good-looking Linux distribution built on Arch Linux, with a Hyprland desktop, snapshot-based safety and three editions.**

Website: https://novaos.aibotv2-hosting.biz · Status: **4.0 pre-release**

> **Heads-up:** NovaOS 4.0 is experimental. The ISOs build and boot, but the installer has not been tested on real hardware yet. Try it in a virtual machine first.

---

## What is NovaOS?

NovaOS uses the Arch Linux repositories as its package base and adds its own layer on top: a themed Wayland desktop, a friendly package and system tool (`nova`), an installer with snapshots and optional disk encryption, a custom boot animation, and three editions for different uses. A NovaOS-only repository (`[nova]`) and a custom compositor are planned (see the roadmap).

## Editions

| Edition | For | Highlights |
|---|---|---|
| **Desktop** | Everyday use | Hyprland session, navy/cyan theme, Firefox, file manager, PipeWire audio, Bluetooth, Wi-Fi applet |
| **Gaming** | Playing | Everything in Desktop plus Steam, Wine, gamescope, gamemode, MangoHud, 32-bit Vulkan/Mesa stacks, GPU driver helper |
| **Server** | Headless machines | Docker, Podman, Buildah, Cockpit web dashboard, fail2ban, firewall with safe defaults (SSH and Cockpit open) |

## Features in 4.0

- **Hyprland desktop** with rounded corners, blur, animations, a Waybar panel, Fuzzel launcher, Mako notifications and a lock screen (hyprlock/hypridle). Falls back to labwc when Hyprland cannot start (for example in a VM without 3D).
- **`nova`**, the NovaOS tool: install, remove, update and search packages; take snapshots; roll back; detect and install GPU drivers; run a health check.
- **Snapshots and rollback** using Btrfs and snapper, with a snapshot taken automatically before package upgrades and snapshot entries in the GRUB menu.
- **Installer (`nova-install`)** with UEFI, Btrfs subvolumes, optional LUKS2 encryption, snapper and GRUB set up for you.
- **Nova shell, first version:** control center (`Super+C`), power menu (`Super+X`) and a first-run Welcome guide.
- **Boot animation:** a custom Plymouth theme (logo, spinner, progress bar, encrypted-disk password prompt).
- **Hardware helper:** `nova drivers` detects Intel, AMD or NVIDIA GPUs and installs the matching stack.
- **Automated builds:** GitHub Actions builds each edition, boots it in QEMU as a smoke test, and publishes releases on version tags.
- **ARM64 (experimental):** an Arch Linux ARM based image for Desktop and Server, runnable in QEMU.

## Quick start

### Try it in a virtual machine

1. Download an ISO from [Releases](../../releases) (or from the **Artifacts** of a workflow run).
2. Verify it: `sha256sum -c novaos-desktop-4.0-x86_64.iso.sha256`
3. Boot it:
   ```
   tools/run-qemu.sh x86 novaos-desktop-4.0-x86_64.iso
   ```
   Add `vnc` or `serial` as a third argument for a headless run.
4. To install, open a terminal in the live system and run `sudo nova-install`. **It erases the disk you choose.**

### Build an ISO yourself

- **On GitHub (works from a phone):** Actions → *Build NovaOS ISO* → Run workflow → pick an edition.
- **On Arch Linux:** `sudo pacman -S archiso`, then `sudo bash build/build-edition.sh desktop 4.0`. The ISO lands in `out/`.
- **ARM64 image:** Actions → *Build NovaOS ARM64 image (experimental)*.

## Using `nova`

```
nova install <pkg...>     install packages
nova remove <pkg...>      remove packages and unused dependencies
nova update               upgrade the whole system (snapshot first)
nova search <term>        search the repositories
nova snapshot [note]      create a snapshot now
nova snapshots            list snapshots
nova rollback <number>    undo changes since a snapshot
nova drivers              install the right graphics drivers
nova doctor               check system health
```

## Desktop keybinds

| Keys | Action |
|---|---|
| `Super` + `Enter` | Terminal |
| `Super` + `D` | App launcher |
| `Super` + `C` | NovaOS control center |
| `Super` + `X` | Power menu |
| `Super` + `Q` | Close window |
| `Super` + `F` / `V` | Fullscreen / floating |
| `Super` + `1`–`5` | Switch workspace |
| `Super` + `L` | Lock screen |
| `Super` + `F1` | Full keybind list |

## Repository layout

```
.github/workflows/   CI: ISO builds, QEMU smoke test, ARM64 image
build/               ISO builder, ARM64 image builder, package lists, system overlay
tools/               run-qemu.sh
branding/  docs/  packages/  releng/  website/   (existing project folders)
```

## Status

| Area | State |
|---|---|
| ISO build (Desktop) and QEMU boot to login | Working in CI |
| Gaming and Server ISOs | Built by the same pipeline, not yet verified |
| Installer on real hardware | **Untested** |
| Hyprland session on real GPUs | **Untested** |
| ARM64 image | Experimental |
| Rollback | File-level (snapper) plus GRUB snapshot entries. Not an image-based atomic update system |

## Roadmap

- **2027:** NovaOS 4.0 stable. Tested installer, hosted and signed `[nova]` repository, wallpapers and a GTK/icon/cursor theme.
- **2028:** Graphical Nova shell and settings app, app store, theme engine, phone companion app for builds.
- **2029:** The full vision: a polished desktop on every edition, with NovaOS-specific components replacing the stopgaps (including a custom compositor if it proves worthwhile).

## Credits

Built on [Arch Linux](https://archlinux.org), [archiso](https://gitlab.archlinux.org/archlinux/archiso), [Hyprland](https://hyprland.org), [Plymouth](https://www.freedesktop.org/wiki/Software/Plymouth/), [snapper](http://snapper.io) and the wider open-source ecosystem. NovaOS is an independent project and is not affiliated with Arch Linux.

## License

Add a `LICENSE` file to the repository (MIT or GPL-3.0 are common choices) and name it here.

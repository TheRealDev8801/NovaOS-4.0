# NovaOS 5.0: the new generation

**A fast, good-looking Linux distribution built on Arch Linux, with a Hyprland desktop, a graphical login, its own settings app, snapshot-based safety and three editions (x86_64 and ARM64).**

Website: https://novaos.aibotv2-hosting.biz · Status: **5.0 pre-release**

> **Heads-up:** NovaOS 5.0 is experimental. The ISOs build and boot in CI, but the installer, the Hyprland session and the ARM64 files are not yet confirmed on real hardware. Try it in a virtual machine first.

---

## What is new in 5.0

- **Graphical login screen** (greetd + ReGreet) with the NovaOS aurora wallpaper and dark theme, listing the NovaOS and NovaOS Lite sessions.
- **NovaOS Settings** (`Super` + `,`): overview, wallpaper, network, Bluetooth, sound, brightness, keyboard layout, updates, snapshots and system health.
- **Aurora desktop**: floating top bar, bottom dock, rounded windows, navy/cyan theme, translucent terminal, themed launcher and notifications.
- **NovaOS Lite**: a Wayland session (labwc, software rendering) used automatically when there is no GPU, so the desktop also works in emulators.
- **Installer**: keyboard layout choice, unattended mode, UEFI with Btrfs, optional LUKS2 encryption, snapper snapshots, boot animation.
- **Tested in CI**: every release boots each ISO, installs the server and desktop editions onto a blank virtual disk, and saves screenshots of the desktop.
- **ARM64** (experimental): disk images and live ISOs for the server and desktop editions.

## Editions

| Edition | For | Highlights |
|---|---|---|
| **Desktop** | Everyday use | Hyprland session, graphical login, Settings, Firefox, files, PipeWire audio, Bluetooth |
| **Gaming** | Playing | Desktop plus Steam, Wine, gamescope, gamemode, MangoHud, 32-bit Vulkan/Mesa stacks (x86_64 only) |
| **Server** | Headless machines | Docker, Podman, Buildah, Cockpit web dashboard, fail2ban, firewall with safe defaults |

## Quick start

1. Download an ISO from [Releases](../../releases) and check it: `sha256sum -c <file>.sha256`
2. Boot it in QEMU: `tools/run-qemu.sh x86 novaos-desktop-5.0-x86_64.iso`
3. To install, open a terminal in the live system and run `sudo nova-install`. **It erases the disk you choose.**
4. ARM64: `xz -d novaos-server-5.0-aarch64.img.xz`, then `tools/run-qemu.sh arm novaos-server-5.0-aarch64.img serial` (login `nova` / `nova`).

Build it yourself on GitHub: Actions → *Build NovaOS ISO* → Run workflow, or publish a release and everything builds by itself.

## Using `nova`

```
nova install <pkg...>     install packages          nova snapshot [note]    create a snapshot
nova remove <pkg...>      remove packages           nova snapshots          list snapshots
nova update               upgrade the system        nova rollback <number>  undo changes since a snapshot
nova search <term>        search the repositories   nova drivers            install graphics drivers
nova doctor               check system health       nova version            print the version
```

## Desktop keybinds

| Keys | Action | Keys | Action |
|---|---|---|---|
| `Super` + `Enter` | Terminal | `Super` + `L` | Lock screen |
| `Super` + `D` | App launcher | `Super` + `C` | Control center |
| `Super` + `,` | Settings | `Super` + `X` | Power menu |
| `Super` + `Q` | Close window | `Super` + `F1` | Full keybind list |

## Status

| Area | State |
|---|---|
| ISO builds and QEMU boot to login | Working in CI |
| Unattended install and desktop screenshots in CI | New jobs, results to be confirmed |
| Graphical login, Settings app, Hyprland on real GPUs | **Untested** |
| ARM64 images and ISOs | Experimental, boot not confirmed |
| Rollback | File-level (snapper) plus GRUB snapshot entries, not image-based atomic updates |

## Roadmap

- **Next:** signed `[nova]` repository so `nova update` also delivers NovaOS updates, a theme engine, a Store GUI, more languages.
- **Later:** phone companion app for builds, a custom compositor if it proves worthwhile.

## Credits

Built on [Arch Linux](https://archlinux.org), [archiso](https://gitlab.archlinux.org/archlinux/archiso), [Hyprland](https://hyprland.org), [greetd](https://sr.ht/~kennylevinsen/greetd/), [ReGreet](https://github.com/rharish101/ReGreet), [Plymouth](https://www.freedesktop.org/wiki/Software/Plymouth/), [snapper](http://snapper.io). NovaOS is independent and not affiliated with Arch Linux.

## License

Add a `LICENSE` file to the repository (MIT or GPL-3.0 are common choices) and name it here.

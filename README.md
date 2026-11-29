<p align="center">
  <img src="pkgs/dawn-looks/icons/dawn.svg" width="96" alt="Dawn logo">
</p>

<h1 align="center">Dawn</h1>

<p align="center">
  A Linux desktop for people who just want a computer that works.<br>
  Built on NixOS and KDE Plasma.
</p>

<p align="center">
  <img src="docs/screenshots/looks-mac.png" width="820" alt="The Dawn welcome app switching the desktop to the Mac-style look in dark mode">
</p>

---

I put Linux on my family's computers, and I wanted something I could install once and stop
worrying about. NixOS is great at that part: every update is all-or-nothing, and you can
always go back. But NixOS on its own expects you to write config files. Dawn is NixOS with
that part hidden. You install it from a USB stick, pick how you want it to look, choose
some apps, and that's it. No terminal, no config files.

It's also the image I hand to anyone else who asks.

## What you get

- **A welcome app on first login.** Connect to Wi-Fi, pick a look, tick the apps you want.
  It takes about two minutes and you can reopen it from the menu any time.
- **Two looks, switchable any time.** *Like Windows* (start button and taskbar at the
  bottom) or *Like a Mac* (menu bar on top, dock at the bottom), light or dark, with three
  text sizes. The change happens live, so you can see it before you commit.
- **Drivers that set themselves up.** NVIDIA graphics, older Broadcom Wi-Fi and 2016–17
  MacBook Pro keyboards work after the install with nothing to click. Dawn checks the
  hardware at every start, so a new graphics card gets the right driver too.
- **An App Store.** It's KDE Discover with Flathub behind it, so Firefox, Spotify, Steam,
  Zoom, LibreOffice, Discord and the rest are one click each.
- **Updates you don't have to think about.** The system checks once a week and applies the
  update the *next* time you start the computer, so it never changes underneath you. Apps
  update daily.
- **An Undo button.** After each update Dawn asks if everything's fine. If something
  isn't, one click takes you back to how it was before.
- **Downloaded programs just run.** AppImages and generic Linux binaries work, Windows
  documents get the fonts they expect, and Bottles is one tick away for Windows apps.
- **Optional remote help.** Turn it on and the menu gets a *Get help from Sam* entry that
  lets someone you trust see and fix the computer (using RustDesk). It's off by default.

## Screenshots

| | |
|---|---|
| ![Welcome screen](docs/screenshots/welcome.png) | ![Picking a look](docs/screenshots/looks.png) |
| First login: the welcome app | Pick *Like Windows* or *Like a Mac* |
| ![Choosing apps](docs/screenshots/apps.png) | ![App Store](docs/screenshots/appstore.png) |
| Tick the apps you want, or start from a bundle | The App Store, backed by Flathub |
| ![Windows-style desktop](docs/screenshots/start-menu.png) | ![Mac-style desktop](docs/screenshots/desktop-mac.png) |
| *Like Windows*, with the start menu open | *Like a Mac*, in dark mode |

## Hardware

| | |
|---|---|
| Intel and AMD graphics | Work out of the box |
| NVIDIA RTX 20 series and newer (and GTX 16) | NVIDIA's driver with its open kernel module |
| NVIDIA GTX 750 to GTX 10 series | NVIDIA's 580 driver |
| NVIDIA GTX 600/700 (Kepler) and older | The basic open driver (nouveau): works, slower |
| Laptops with Intel/AMD *and* NVIDIA graphics | The Intel/AMD chip runs the screen; right-click an app → *Run on discrete GPU* |
| Broadcom Wi-Fi that only Broadcom's `wl` driver supports | Turned on, with a one-time note that `wl` has known security holes |
| MacBook Pro 2016–17 | Keyboard and trackpad, also at the password prompt; FaceTime HD camera |
| Macs with a T2 chip (2018–20) | Not supported |

Every machine with NVIDIA graphics also gets a **safe graphics** entry in the boot menu,
which starts without the NVIDIA driver. If a driver update ever stops the desktop from
appearing, pick that entry and press Undo.

## Installing

You need a 64-bit PC (roughly 2015 or newer, 8 GB of RAM is comfortable), an 8 GB or
bigger USB stick, and **an internet connection during the install**.

1. Build the ISO (see below) and write it to the USB stick. On Linux:
   ```sh
   sudo dd if=dawn-v2-x86_64.iso of=/dev/sdX bs=4M conv=fsync status=progress
   ```
   On Windows or macOS, [balenaEtcher](https://etcher.balena.io/) or
   [Rufus](https://rufus.ie/) do the same job.
2. **Turn off Secure Boot** in the computer's firmware settings. The live USB isn't signed
   yet.
3. Boot from the stick. You'll land on a live desktop where you can try things out.
4. Connect to Wi-Fi from the network icon at the bottom right, then double-click
   **Install Dawn**.
5. Pick your language, your timezone and a user name, then choose:
   - **Erase disk**, which wipes everything on the selected disk, or
   - **Install alongside**, which keeps Windows. If Windows uses BitLocker, write down
     your recovery key first. Windows may ask for it the next time it starts.
6. Restart when it's done, take the stick out, and you're in.

<p align="center">
  <img src="docs/screenshots/login.png" width="640" alt="The Dawn login screen after installing">
</p>

## Building the ISO

You'll need Nix with flakes turned on.

```sh
git clone https://github.com/shh-k/dawn
cd dawn
nix build .#iso
ls result/iso/          # dawn-v2-x86_64.iso, about 3.8 GB
```

`nix flake check` runs the test suite: NixOS VM tests for the desktop, the welcome app, the
looks, updates and undo, plus a boot test of the ISO under both UEFI and legacy BIOS.

## How it works

An installed Dawn machine has four files in `/etc/nixos`:

```
flake.nix                    # follows github:shh-k/dawn/release
configuration.nix            # written by the installer: user, language, boot loader
hardware-configuration.nix   # detected during the install
facter.json                  # hardware report (nixos-facter), kept current at every start
```

`flake.nix` is the same on every machine. It points at this repo's `release` branch, which
only moves to tags that have been installed and tested in a VM. The weekly update fetches
that branch, builds the new system, and makes it the default for the next boot. Because
NixOS keeps the previous system around, Undo is just "boot the one before".

Drivers come from `facter.json`. `dawn-hardware` rewrites it at boot when the set of PCI
devices changes (USB plugs never count) and rebuilds the system. Machines installed with
version 1 get their first report this way on the update to 2.0, without anyone editing
their `flake.nix`.

What Dawn builds itself (the App Store, its tools, the NVIDIA open module for the current
kernel) comes from a binary cache at `shh-k.cachix.org`, which CI fills on every push to
`release`. Everything else comes from `cache.nixos.org`. If the Dawn cache is unreachable,
the machine builds those parts itself.

If you're setting up a machine for someone, you can add things to `configuration.nix`
yourself. For example, to turn on remote help:

```nix
dawn.family = {
  enable = true;
  helperName = "Sam";   # shows up as "Get help from Sam"
};
```

The rest of the repo:

```
modules/      what every Dawn machine gets (desktop, updates, undo, looks, welcome, ...)
pkgs/         the welcome app, the two looks, the undo helper, the App Store,
              the hardware detector and a patched nixos-facter
installer/    the ISO and Dawn's tweaks to Calamares
templates/    the flake.nix the installer writes
tests/        VM and evaluation tests, run by `nix flake check`
hosts/        a throwaway VM and a CI-only NVIDIA machine (never installed)
.github/      the workflow that fills the binary cache
```

## Known limits

This is version 2. Things that don't work yet:

- **Secure Boot** has to be off.
- **NVIDIA GTX 600/700 and older** use the basic open driver. NVIDIA's 470 driver for them
  doesn't support the kernel Dawn uses.
- **Macs with a T2 chip** (2018–20) need a patched kernel and aren't supported.
- **NVIDIA GTX 750 to 10 series** compile their driver on the machine after each kernel
  update (a few minutes), since that driver's closed kernel module isn't in Dawn's cache.
- The installer's partition page has two lines of new wording that are only in English.
- There's no "Simple" big-tile look yet.

## Thanks

Dawn is mostly other people's work, put together carefully:
[NixOS](https://nixos.org), [KDE Plasma](https://kde.org/plasma-desktop/),
[Calamares](https://calamares.io), [Flathub](https://flathub.org) and
[RustDesk](https://rustdesk.com).

## License

GPL-3.0-or-later. See [LICENSE](LICENSE). The installer changes are a patch on
calamares-nixos-extensions, which is GPL-3.0 too.

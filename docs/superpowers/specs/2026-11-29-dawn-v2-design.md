# Dawn 2.0 design

Plan: [`../plans/2026-11-29-dawn-v2.md`](../plans/2026-11-29-dawn-v2.md). This is what was built and why.

## Goal
Version 1 left NVIDIA on nouveau, Broadcom `wl`-only Wi-Fi dead and 2016–17 MacBook Pro keyboards dead at the
LUKS prompt. 2.0 makes the hardware a machine actually has decide its drivers, on fresh installs *and* on
machines installed with 1.0, with nobody editing a config file. Plus: a What's New window, the App Store name
everywhere, a binary cache, and Dawn's own identity (item 11, separate design pass with live mockups).

## Architecture
- **One detector.** `nixos-facter` (patched: skips SPI touchpads instead of crashing, found on a MacBookPro14,1)
  writes `/etc/nixos/facter.json`. nixpkgs' `hardware.facter` modules turn it into firmware, microcode, initrd
  storage modules and AMD/Intel graphics. Dawn adds `modules/hardware/{nvidia,broadcom,apple}.nix` for what
  facter skips.
- **Reaching installed machines.** `dawn.lib.mkSystem` looks for `facter.json` beside any path module
  (`hardware-configuration.nix`) and sets `hardware.facter.reportPath`. Installed `flake.nix` files are never
  rewritten, so this must live in Dawn's flake, which updates.
- **Keeping it current.** `dawn-hardware` runs at boot, compares the PCI device set with the report, and on a
  change rewrites the report and rebuilds (restart notice). PCI-only, so USB plugs never trigger a rebuild. A 1.0
  machine has no report: the first boot after the update writes one.
- **Installer** writes the report at install time (failure only warns); the ISO loads `wl` live for wl-only chips.
- **What's New.** `whatsnew.json` at the repo root ships in `dawn-welcome`; the undo notifier says "Dawn updated to
  X" with *What's new* + *Undo* only when the version changed (`~/.local/state/dawn/last-version`).
- **App Store.** Discover rebuilt with `i18n("Discover")` → `i18n("App Store")`; the build fails if fewer than 3
  occurrences are found, so a Discover update can't silently undo it.
- **Binary cache.** `shh-k.cachix.org` after `cache.nixos.org`, `connect-timeout = 5`, on installed machines and the
  install USB. `.github/workflows/cache.yml` builds the `vm` toplevel, the CI-only `ci-nvidia-turing` toplevel and
  the patched facter on pushes to `release`/`v2`.

## Rulings (decision — cost if wrong)
- NVIDIA generation by PCI device id: ≥ 0x1e00 Turing+ → current driver, open module; ≥ 0x1340 → `legacy_580`,
  closed module; older → nouveau (470 is patched only to kernel 6.12, Dawn runs 6.18) — GTX 600/700 get nouveau speed.
- Hybrid laptops: PRIME offload, `switcheroo-control` for Plasma's *Run on discrete GPU*; fine-grained power
  management only on Turing+.
- Every NVIDIA machine gets a `safe-graphics` boot entry without the driver — a fresh install has no older system to
  Undo to — one extra boot entry.
- Broadcom `wl`: enable it and tell the user once (known CVEs) — no Wi-Fi at all is worse for most people.
- `facter.json` found by mkSystem, not a new `flake.nix` line — none.
- `legacy_580` not built or pushed by CI (closed kernel module, redistribution in doubt) — Pascal machines compile it
  locally after kernel updates, a few minutes.
- ISO not built by CI (5 GB free Cachix tier; only dt builds ISOs) — none for users.
- What's New shown only on a Dawn version change; weekly routine updates keep "Your computer updated" — none.

## Not supported
Secure Boot, T2 Macs (2018–20), Kepler and older NVIDIA on the proprietary driver.

## Verification
Eval checks (`tests/eval.nix`, `tests/hardware.nix`: Turing desktop, hybrid Intel+Pascal, AMD+Ampere, Kepler,
BCM4360 Mac, BCM43602, plain Intel, no report), the `appstore` build check, unit tests in each package's
checkPhase, VM tests (`hardware-detect`, `welcome` incl. What's New, `base`, `updates`, `undo`, `looks`,
`iso-boot`). Before `release` moves: v2 ISO UEFI + BIOS VM installs and a v1 → v2 upgrade in a VM.

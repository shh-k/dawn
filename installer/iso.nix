# The Dawn install USB: the NixOS Plasma 6 + Calamares live ISO, dressed as Dawn
# (same look, App Store and compatibility as an installed machine) with Dawn's Calamares.
{ lib, pkgs, modulesPath, dawn, nixpkgs, dawnFlakeUrl, ... }:
let
  # Dawn's own packages that the live system doesn't already carry (they are not on
  # cache.nixos.org): the install copies them from the USB instead of building them.
  # Everything else an installed machine needs comes from cache.nixos.org (install needs internet).
  dawnOnly = [
    (pkgs.callPackage ../pkgs/dawn-welcome { })
    (pkgs.callPackage ../pkgs/dawn-undo { })
  ];
in
{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-graphical-calamares-plasma6.nix"
    ../modules/base.nix
    ../modules/compat.nix
    ../modules/looks.nix
  ];

  nixpkgs.overlays = [
    (final: prev: rec {
      calamares-nixos = prev.callPackage ./calamares {
        inherit (prev) calamares calamares-nixos-extensions;
        dawnUrl = dawnFlakeUrl;
        dawnSrc = dawn.outPath;
      };
      calamares-nixos-extensions = calamares-nixos.extensions;
    })
  ];

  system.nixos.distroName = "Dawn";
  system.nixos.distroId = "dawn";
  nixpkgs.config.allowUnfree = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  isoImage.edition = "dawn";
  image.baseName = lib.mkForce "dawn-v1-x86_64";

  # One display manager: Dawn's SDDM (what installed machines use), still logging in the
  # live user automatically as the upstream ISO does.
  services.displayManager.plasma-login-manager.enable = lib.mkForce false;

  # The live system never imports a ZFS root; silences the 26.05 default-change warning.
  boot.zfs.forceImportRoot = false;

  system.extraDependencies = [ dawn.outPath nixpkgs.outPath ] ++ dawnOnly;
}

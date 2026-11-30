# The Dawn install USB: the NixOS Plasma 6 + Calamares live ISO, dressed as Dawn
# (same look, App Store and compatibility as an installed machine) with Dawn's Calamares.
{ lib, pkgs, config, modulesPath, dawn, nixpkgs, dawnFlakeUrl, ... }:
let
  # Dawn's own packages that the live system doesn't already carry (they are not on
  # cache.nixos.org): the install copies them from the USB instead of building them.
  # Everything else an installed machine needs comes from cache.nixos.org (install needs internet).
  facter = pkgs.callPackage ../pkgs/nixos-facter { };
  dawnOnly = [
    (pkgs.callPackage ../pkgs/dawn-welcome { })
    (pkgs.callPackage ../pkgs/dawn-undo { })
    (pkgs.callPackage ../pkgs/dawn-hardware { })
    facter
  ];
  wlIds = import ../modules/hardware/broadcom-wl-ids.nix;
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
        dawnFacter = "${facter}/bin/nixos-facter";
      };
      calamares-nixos-extensions = calamares-nixos.extensions;
    })
  ];

  # A 20-minute install leaves the screen idle long enough to lock, and the live user's password is
  # empty, which nobody would guess. The live USB never locks.
  environment.etc."xdg/kscreenlockerrc".text = ''
    [Daemon]
    Autolock=false
    LockOnResume=false
  '';

  system.nixos.distroName = "Dawn";
  system.nixos.distroId = "dawn";
  nixpkgs.config.allowUnfree = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  isoImage.edition = "dawn";
  image.baseName = lib.mkForce "dawn-v2-x86_64";

  # One display manager: Dawn's SDDM (what installed machines use), still logging in the
  # live user automatically as the upstream ISO does.
  services.displayManager.plasma-login-manager.enable = lib.mkForce false;

  # The live system never imports a ZFS root; silences the 26.05 default-change warning.
  boot.zfs.forceImportRoot = false;

  system.extraDependencies = [ dawn.outPath nixpkgs.outPath ] ++ dawnOnly;
  environment.systemPackages = [ facter ];

  # Installing needs internet, so the live session must run Wi-Fi chips only Broadcom's wl driver
  # supports. wl is never auto-loaded (it also claims chips the in-kernel drivers run better); this
  # loads it only when one of the wl-only chips is present.
  boot.extraModulePackages = [ config.boot.kernelPackages.broadcom_sta ];
  boot.blacklistedKernelModules = [ "wl" ];
  nixpkgs.config.allowInsecurePredicate = p: lib.hasPrefix "broadcom-sta" (lib.getName p);
  systemd.services.dawn-live-wl = {
    description = "Load Broadcom wl for Wi-Fi chips only it supports";
    wantedBy = [ "multi-user.target" ];
    before = [ "NetworkManager.service" ];
    path = [ pkgs.kmod ];
    serviceConfig = { Type = "oneshot"; RemainAfterExit = true; };
    script = ''
      for d in /sys/bus/pci/devices/*; do
        [ "$(cat $d/vendor)" = 0x14e4 ] || continue
        case "$(cat $d/device)" in
          ${lib.concatMapStringsSep "|" (i: "0x${i}") wlIds})
            modprobe -r b43 bcma ssb brcmsmac 2>/dev/null || true
            modprobe wl
            exit 0 ;;
        esac
      done
    '';
  };
}

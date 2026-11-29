# Broadcom Wi-Fi chips that only Broadcom's own "wl" driver runs (list: broadcom-wl-ids.nix).
# wl is closed and unmaintained, with known security holes (CVE-2019-9501/9502), so Dawn enables it
# (no Wi-Fi at all is worse for most people) and tells the user once (dawn.hardware.broadcomWl).
{ lib, config, ... }:
let
  h = config.dawn.hardware.lib;
  wlOnly = h.hexes (import ./broadcom-wl-ids.nix);
in
{
  options.dawn.hardware.broadcomWl = lib.mkOption {
    type = lib.types.bool;
    default = h.has 5348 wlOnly;
    description = "Use Broadcom's wl Wi-Fi driver. On by default when facter found a chip only wl supports.";
  };

  config = lib.mkIf config.dawn.hardware.broadcomWl {
    boot.extraModulePackages = [ config.boot.kernelPackages.broadcom_sta ];
    boot.kernelModules = [ "wl" ];
    boot.blacklistedKernelModules = [ "b43" "bcma" "ssb" "brcmsmac" ];
    nixpkgs.config.allowInsecurePredicate = p: lib.hasPrefix "broadcom-sta" (lib.getName p);
  };
}

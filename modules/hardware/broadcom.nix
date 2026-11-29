# Broadcom Wi-Fi chips that only Broadcom's own "wl" driver runs (the in-kernel b43 needs firmware
# NixOS can't ship; brcmsmac/brcmfmac chips such as BCM4313, BCM43224/5 and BCM43602 are left alone).
# wl is closed and unmaintained, with known security holes (CVE-2019-9501/9502), so Dawn enables it
# (no Wi-Fi at all is worse for most people) and tells the user once (dawn.hardware.broadcomWl).
{ lib, config, ... }:
let
  h = config.dawn.hardware.lib;
  wlOnly = h.hexes [
    "4311" "4312" "4315"            # BCM4311, BCM4312
    "4328" "4329" "432a"            # BCM4321
    "432b" "432c" "432d"            # BCM4322
    "4331"                          # BCM4331
    "4358" "4359"                   # BCM43227, BCM43228
    "4360" "43a0" "43b1"            # BCM4360, BCM4352
    "4365"                          # BCM43142
  ];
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

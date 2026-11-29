# Drivers nixpkgs' own facter modules don't cover. Each reads /etc/nixos/facter.json (via
# hardware.facter.report, wired up by dawn.lib.mkSystem) and does nothing without a report.
{ lib, config, pkgs, ... }:
let
  tool = pkgs.callPackage ../../pkgs/dawn-hardware { };
  report = config.hardware.facter.report;
  # Every PCI device in the report, whatever class facter filed it under.
  devices = lib.filter (d: builtins.isAttrs d && d ? vendor.value && d ? device.value)
    (lib.concatLists (lib.filter builtins.isList (lib.attrValues (report.hardware or { }))));
in
{
  imports = [ ./nvidia.nix ./broadcom.nix ./apple.nix ];

  options.dawn.hardware.lib = lib.mkOption {
    internal = true;
    readOnly = true;
    type = lib.types.raw;
    description = "Helpers shared by the hardware modules.";
  };

  config.environment.systemPackages = [ tool.facter ];

  # Installed machines only (the installer writes /etc/nixos/flake.nix): rescan every boot. New
  # hardware, or a v1 machine that never had a report, gets facter.json rewritten and a rebuild for
  # the next boot; the user is then offered a restart. Mice and USB sticks never trigger it.
  config.systemd.services.dawn-hardware-detect = {
    description = "Check whether this computer's hardware changed";
    wantedBy = [ "multi-user.target" ];
    unitConfig.ConditionPathExists = "/etc/nixos/flake.nix";
    serviceConfig = { Type = "exec"; ExecStart = "${tool}/bin/dawn-hardware detect"; Nice = 10; };
  };
  config.systemd.services.dawn-hardware-apply = {
    description = "Set up drivers for this computer's hardware";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ config.system.build.nixos-rebuild config.nix.package pkgs.gitMinimal pkgs.coreutils ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${tool}/bin/dawn-hardware apply";
      Nice = 10;
      IOSchedulingClass = "idle";
    };
  };
  config.systemd.tmpfiles.rules = [ "d /run/dawn 0755 root root -" ];
  config.systemd.user.services.dawn-hardware-notify = {
    description = "Offer a restart after Dawn set up new drivers";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    environment.DAWN_BROADCOM_WL = if config.dawn.hardware.broadcomWl then "1" else "0";
    serviceConfig = { Type = "exec"; ExecStart = "${tool}/bin/dawn-hardware notify"; };
  };
  config.systemd.user.paths.dawn-hardware-notify = {
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    pathConfig.PathChanged = "/run/dawn/restart-needed";
  };

  config.dawn.hardware.lib = {
    inherit devices;
    has = vendor: ids: lib.any (d: d.vendor.value == vendor && lib.elem d.device.value ids) devices;
    hexes = map lib.fromHexString;
    # facter's sysfs id "0000:06:00.0" (hex) -> the "PCI:6:0:0" (decimal) form hardware.nvidia.prime wants.
    pciBusId = sysfs:
      let
        parts = lib.splitString ":" sysfs;
        df = lib.splitString "." (lib.elemAt parts 2);
      in
      "PCI:${toString (lib.fromHexString (lib.elemAt parts 1))}:${toString (lib.fromHexString (lib.head df))}:${toString (lib.fromHexString (lib.elemAt df 1))}";
    formFactor = (lib.head ((report.hardware.system or [ ]) ++ [ { } ])).form_factor or "unknown";
    manufacturer = report.smbios.system.manufacturer or "";
  };
}

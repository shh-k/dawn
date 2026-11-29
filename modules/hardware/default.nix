# Drivers nixpkgs' own facter modules don't cover. Each reads /etc/nixos/facter.json (via
# hardware.facter.report, wired up by dawn.lib.mkSystem) and does nothing without a report.
{ lib, config, ... }:
let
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

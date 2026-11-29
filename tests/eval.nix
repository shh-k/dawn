# Pure-evaluation checks: fast, no VM. Each entry is { ok; msg; }.
{ self, pkgs, lib }:
let
  cfg = self.nixosConfigurations.vm.config;
  checks = [
    { ok = cfg.system.nixos.distroName == "Dawn"; msg = "distroName is Dawn"; }
    { ok = cfg.system.nixos.distroId == "dawn"; msg = "distroId is dawn"; }
    { ok = cfg.boot.loader.systemd-boot.configurationLimit == 10; msg = "systemd-boot keeps 10 entries"; }
    { ok = cfg.boot.loader.grub.configurationLimit == 10; msg = "GRUB keeps 10 entries"; }
  ];
  failed = builtins.filter (c: !c.ok) checks;
in
assert lib.assertMsg (failed == [ ])
  "eval checks failed: ${lib.concatMapStringsSep ", " (c: c.msg) failed}";
pkgs.runCommand "dawn-eval-check" {
  toplevel = builtins.unsafeDiscardStringContext cfg.system.build.toplevel.drvPath;
} "echo $toplevel > $out"

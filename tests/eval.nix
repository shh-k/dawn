# Pure-evaluation checks: fast, no VM. Each entry is { ok; msg; }.
{ self, pkgs, lib }:
let
  cfg = self.nixosConfigurations.vm.config;
  hasPkg = c: name: builtins.any (p: (p.pname or "") == name) c.environment.systemPackages;
  familyCfg = (self.lib.mkSystem {
    modules = [ ../hosts/vm.nix { dawn.family = { enable = true; helperName = "Sam"; }; } ];
  }).config;
  noNameCfg = (self.lib.mkSystem {
    modules = [ ../hosts/vm.nix { dawn.family.enable = true; } ];
  }).config;
  failedAssertions = c: builtins.filter (a: !a.assertion) c.assertions;
  helpEntry = familyCfg.dawn.family.helpDesktopEntry;
  checks = [
    { ok = cfg.system.nixos.distroName == "Dawn"; msg = "distroName is Dawn"; }
    { ok = cfg.system.nixos.distroId == "dawn"; msg = "distroId is dawn"; }
    { ok = cfg.boot.loader.systemd-boot.configurationLimit == 10; msg = "systemd-boot keeps 10 entries"; }
    { ok = cfg.boot.loader.grub.configurationLimit == 10; msg = "GRUB keeps 10 entries"; }
    { ok = self ? nixosModules.family; msg = "nixosModules.family is exported"; }
    { ok = !(hasPkg cfg "rustdesk"); msg = "family off by default: no RustDesk"; }
    { ok = hasPkg familyCfg "rustdesk"; msg = "family on: RustDesk installed"; }
    { ok = (familyCfg.environment.sessionVariables.DAWN_HELP_NAME or null) == "Sam"; msg = "family on: DAWN_HELP_NAME = helper"; }
    { ok = lib.hasInfix "Name=Get help from Sam" helpEntry && lib.hasInfix "Exec=rustdesk" helpEntry; msg = "family on: 'Get help from Sam' launches RustDesk"; }
    { ok = builtins.any (p: (p.name or "") == "dawn-get-help.desktop") familyCfg.environment.systemPackages; msg = "family on: help entry is in share/applications"; }
    { ok = failedAssertions familyCfg == [ ]; msg = "family with a helper name passes assertions"; }
    { ok = failedAssertions noNameCfg != [ ]; msg = "family without a helper name fails an assertion"; }
  ];
  failed = builtins.filter (c: !c.ok) checks;
in
assert lib.assertMsg (failed == [ ])
  "eval checks failed: ${lib.concatMapStringsSep ", " (c: c.msg) failed}";
pkgs.runCommand "dawn-eval-check" {
  toplevel = builtins.unsafeDiscardStringContext cfg.system.build.toplevel.drvPath;
} "echo $toplevel > $out"

# Opt-in remote help: a trusted family member can see and fix this computer with RustDesk.
# The menu shows "Get help from <name>"; the welcome app's Done page uses DAWN_HELP_NAME.
{ config, lib, pkgs, ... }:
let
  cfg = config.dawn.family;
in
{
  options.dawn.family = {
    enable = lib.mkEnableOption "remote help from a family member (RustDesk)";
    helperName = lib.mkOption {
      type = lib.types.str;
      default = "";
      example = "Sam";
      description = "Who helps: shown as \"Get help from <name>\" in the menu.";
    };
    helpDesktopEntry = lib.mkOption {
      type = lib.types.str;
      internal = true;
      readOnly = true;
      description = "Text of the \"Get help\" menu entry (exposed for tests).";
    };
  };

  config = lib.mkMerge [
    {
      dawn.family.helpDesktopEntry = ''
        [Desktop Entry]
        Type=Application
        Name=Get help from ${cfg.helperName}
        Comment=Let ${cfg.helperName} see and fix this computer
        Exec=rustdesk
        Icon=rustdesk
        Categories=System;
      '';
    }
    (lib.mkIf cfg.enable {
      assertions = [{
        assertion = cfg.helperName != "";
        message = "dawn.family.helperName must be set when dawn.family.enable is true.";
      }];
      environment.systemPackages = [
        pkgs.rustdesk-flutter
        (pkgs.writeTextDir "share/applications/dawn-get-help.desktop" cfg.helpDesktopEntry)
      ];
      environment.sessionVariables.DAWN_HELP_NAME = cfg.helperName;
    })
  ];
}

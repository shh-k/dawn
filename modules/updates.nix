# Hands-off updates: the system follows Dawn's tested `release` branch weekly and applies it at the
# next boot (never mid-session); apps update daily; old generations are cleaned up.
{ lib, pkgs, ... }:
{
  system.autoUpgrade = {
    enable = true;
    flake = "/etc/nixos#dawn";
    flags = [ "--update-input" "dawn" "--no-write-lock-file" ];
    operation = "boot";
    dates = "weekly";
    randomizedDelaySec = "6h";
    persistent = true;
    allowReboot = false;
  };

  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 14d"; };
  nix.optimise.automatic = true;

  # Keep the boot menu short; enough history to roll back a bad update.
  boot.loader.systemd-boot.configurationLimit = lib.mkDefault 10;
  boot.loader.grub.configurationLimit = lib.mkDefault 10;

  systemd.services.dawn-flatpak-update = {
    description = "Update Flatpak apps";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    path = [ pkgs.flatpak ];
    script = "flatpak update -y --noninteractive --system";
    serviceConfig.Type = "oneshot";
  };
  systemd.timers.dawn-flatpak-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = { OnCalendar = "daily"; Persistent = true; RandomizedDelaySec = "1h"; };
  };
}

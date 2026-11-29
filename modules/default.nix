# Everything every Dawn machine gets. Bootloader, users and locale come from the
# installer-written configuration.nix, so nothing here sets them.
{ lib, ... }:
{
  imports = [ ./base.nix ./compat.nix ./updates.nix ./undo.nix ./looks.nix ./welcome.nix ./family.nix ./hardware ];

  system.nixos.distroName = "Dawn";
  system.nixos.distroId = "dawn";

  nixpkgs.config.allowUnfree = true;
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  system.stateVersion = lib.mkDefault "26.05";
}

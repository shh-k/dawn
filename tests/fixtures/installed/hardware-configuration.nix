# Shaped like nixos-generate-config output: sets hostPlatform with mkDefault, as facter also does.
{ lib, ... }:
{
  boot.loader.grub.device = "nodev";
  fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}

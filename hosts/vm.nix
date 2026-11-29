# Throwaway test machine: `nix run .#nixosConfigurations.vm.config.system.build.vm`
{ ... }:
{
  networking.hostName = "dawn-vm";
  boot.loader.grub.device = "nodev";
  fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };

  users.users.demo = {
    isNormalUser = true;
    password = "demo";
    extraGroups = [ "wheel" "networkmanager" ];
  };

  virtualisation.vmVariant.virtualisation = { memorySize = 4096; cores = 4; };
}

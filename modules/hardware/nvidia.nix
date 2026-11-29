# NVIDIA: pick the driver branch from the GPU's PCI device id.
#   Turing and newer (>= 0x1e00): current driver, open kernel module (NVIDIA's recommendation).
#   Maxwell, Pascal, Volta (0x1340-0x1dff): the 580 legacy branch, proprietary module.
#   Kepler and older: nouveau. The 470 branch is only patched up to kernel 6.12.
# Laptops that also have an Intel/AMD GPU get PRIME offload: the iGPU drives the screen, apps run on
# the NVIDIA card on request ("Run on discrete GPU" in Plasma). Every NVIDIA machine also gets a
# "safe-graphics" boot entry without the driver, the way back if a driver update can't start the desktop.
{ lib, config, ... }:
let
  h = config.dawn.hardware.lib;
  cfg = config.dawn.hardware.nvidia;
  gpus = config.hardware.facter.report.hardware.graphics_card or [ ];
  vendorOf = g: g.vendor.value or 0;
  nvidiaGpu = lib.findFirst (g: vendorOf g == 4318) null gpus;
  igpu = lib.findFirst (g: lib.elem (vendorOf g) [ 32902 4098 ]) null gpus;
  id = nvidiaGpu.device.value or 0;
  generation =
    if nvidiaGpu == null then null
    else if id >= 7680 then "turing+"   # 0x1e00
    else if id >= 4928 then "legacy"    # 0x1340, first Maxwell
    else "kepler";
  hybrid = igpu != null && !(lib.elem h.formFactor [ "desktop" "server" ]);
  nvPkgs = config.boot.kernelPackages.nvidiaPackages;
in
{
  options.dawn.hardware.nvidia = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = lib.elem generation [ "turing+" "legacy" ];
      description = "Use NVIDIA's driver. On by default when facter found a supported NVIDIA GPU.";
    };
    generation = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [ "turing+" "legacy" "kepler" ]);
      default = generation;
      readOnly = true;
      description = "Which driver family the detected NVIDIA GPU needs (null: none found).";
    };
  };

  config = lib.mkIf cfg.enable (lib.mkMerge [
    {
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware.graphics.enable = true;
      hardware.nvidia = {
        modesetting.enable = true;
        open = generation == "turing+";
        package = if generation == "turing+" then nvPkgs.production else nvPkgs.legacy_580;
        nvidiaSettings = true;
      };
      specialisation.safe-graphics.configuration = {
        system.nixos.tags = [ "safe-graphics" ];
        dawn.hardware.nvidia.enable = lib.mkForce false;
      };
    }
    (lib.mkIf hybrid {
      hardware.nvidia.prime = {
        offload.enable = true;
        offload.enableOffloadCmd = true;
        nvidiaBusId = h.pciBusId nvidiaGpu.sysfs_bus_id;
      } // (if vendorOf igpu == 32902
        then { intelBusId = h.pciBusId igpu.sysfs_bus_id; }
        else { amdgpuBusId = h.pciBusId igpu.sysfs_bus_id; });
      # Lets the card power off when idle; needs Turing's runtime power management.
      hardware.nvidia.powerManagement.finegrained = generation == "turing+";
      services.switcherooControl.enable = true;
    })
  ]);
}

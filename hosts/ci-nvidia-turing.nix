# CI-only (never installed): a desktop with an RTX 4070 (0x2786), so the cache workflow builds
# and pushes the open NVIDIA module + driver for Dawn's current kernel.
{ ... }:
{
  hardware.facter.report = {
    version = 1;
    system = "x86_64-linux";
    hardware = {
      cpu = [ { vendor_name = "GenuineIntel"; } ];
      system = [ { form_factor = "desktop"; } ];
      graphics_card = [ {
        vendor.value = 4318;
        device.value = 10118;
        sysfs_bus_id = "0000:01:00.0";
        driver_modules = [ "nouveau" ];
      } ];
    };
    smbios.system.manufacturer = "Dawn CI";
  };
}

# Intel Macs. 2016-17 MacBook Pros wire the keyboard and trackpad over SPI: without these modules in
# the initrd the keyboard is dead at an encryption password prompt. T2 Macs (2018-20) need a patched
# kernel and aren't supported. FaceTime HD cameras (14e4:1570) need the reverse-engineered facetimehd driver.
{ lib, config, ... }:
let
  h = config.dawn.hardware.lib;
  apple = h.manufacturer == "Apple Inc.";
in
{
  config = lib.mkIf apple {
    boot.initrd.kernelModules = [ "applespi" "spi_pxa2xx_platform" "intel_lpss_pci" ];
    hardware.facetimehd.enable = h.has 5348 [ 5488 ];
  };
}

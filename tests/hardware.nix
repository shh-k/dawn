# Hardware rules (modules/hardware): pure evaluation against facter-shaped reports, no VM.
# Device ids are real: GTX 1050 Mobile 0x1c8d, RTX 3060 Mobile 0x2520, RTX 4070 0x2786 (dt),
# GTX 780 0x1004 (Kepler), BCM4360 0x43a0, BCM43602 0x43ba (brcmfmac), FaceTime HD 0x1570.
{ self, pkgs, lib }:
let
  intel = 32902; amd = 4098; nvidia = 4318; broadcom = 5348;
  gpu = v: d: bus: { vendor.value = v; device.value = d; sysfs_bus_id = bus; driver_modules = [ "nouveau" ]; };
  dev = v: d: { vendor.value = v; device.value = d; sysfs_bus_id = "0000:03:00.0"; driver_modules = [ ]; };
  report = { gpus ? [ ], nets ? [ ], cams ? [ ], form ? "laptop", maker ? "LENOVO" }: {
    version = 1;
    system = "x86_64-linux";
    hardware = {
      cpu = [ { vendor_name = "GenuineIntel"; } ];
      system = [ { form_factor = form; } ];
      graphics_card = gpus;
      network_controller = nets;
      multimedia = cams;
    };
    smbios.system.manufacturer = maker;
  };
  machine = r: (self.lib.mkSystem {
    modules = [ ../hosts/vm.nix { hardware.facter.report = r; } ];
  }).config;

  turingDesktop = machine (report { form = "desktop"; gpus = [ (gpu nvidia 10118 "0000:06:00.0") ]; });
  intelPascal = machine (report { gpus = [ (gpu intel 22811 "0000:00:02.0") (gpu nvidia 7309 "0000:01:00.0") ]; });
  amdAmpere = machine (report { gpus = [ (gpu amd 5688 "0000:05:00.0") (gpu nvidia 9504 "0000:01:00.0") ]; });
  intelTuringDesktop = machine (report { form = "desktop"; gpus = [ (gpu intel 18056 "0000:00:02.0") (gpu nvidia 10118 "0000:01:00.0") ]; });
  kepler = machine (report { form = "desktop"; gpus = [ (gpu nvidia 4100 "0000:01:00.0") ]; });
  plainIntel = machine (report { gpus = [ (gpu intel 18056 "0000:00:02.0") ]; nets = [ (dev intel 30196) ]; });
  bcm4360 = machine (report { maker = "Apple Inc."; nets = [ (dev broadcom 17312) ]; cams = [ (dev broadcom 5488) ]; });
  bcm43602 = machine (report { nets = [ (dev broadcom 17338) ]; });
  noReport = self.nixosConfigurations.vm.config;

  nv = c: c.hardware.nvidia;
  hasNvidia = c: lib.elem "nvidia" c.services.xserver.videoDrivers;
  version = c: (nv c).package.version;
  hasWl = c: builtins.any (p: lib.hasPrefix "broadcom-sta" (p.name or "")) c.boot.extraModulePackages;
  safe = c: c.specialisation ? safe-graphics;
  safeCfg = c: c.specialisation.safe-graphics.configuration;
  evaluates = c: builtins.isString c.system.build.toplevel.drvPath;

  checks = [
    # Turing and newer: open kernel module, current driver; desktops get no PRIME.
    { ok = hasNvidia turingDesktop; msg = "RTX 4070 desktop: nvidia driver"; }
    { ok = (nv turingDesktop).open; msg = "RTX 4070: open kernel module"; }
    { ok = lib.versionAtLeast (version turingDesktop) "590"; msg = "RTX 4070: production driver (>= 590)"; }
    { ok = !(nv turingDesktop).prime.offload.enable; msg = "desktop: no PRIME offload"; }
    { ok = turingDesktop.dawn.hardware.nvidia.generation == "turing+"; msg = "RTX 4070 classed turing+"; }
    { ok = evaluates turingDesktop; msg = "RTX 4070 desktop evaluates"; }
    # Maxwell/Pascal: proprietary module from the 580 legacy branch.
    { ok = !(nv intelPascal).open; msg = "GTX 1050: proprietary module"; }
    { ok = lib.hasPrefix "580." (version intelPascal); msg = "GTX 1050: legacy_580 driver"; }
    # Hybrid laptops: PRIME offload with decimal bus ids.
    { ok = (nv intelPascal).prime.offload.enable; msg = "Intel+GTX 1050 laptop: PRIME offload"; }
    { ok = (nv intelPascal).prime.intelBusId == "PCI:0:2:0"; msg = "Intel bus id PCI:0:2:0"; }
    { ok = (nv intelPascal).prime.nvidiaBusId == "PCI:1:0:0"; msg = "NVIDIA bus id PCI:1:0:0"; }
    { ok = !(nv intelPascal).powerManagement.finegrained; msg = "Pascal: no fine-grained power management"; }
    { ok = (nv amdAmpere).prime.amdgpuBusId == "PCI:5:0:0"; msg = "AMD+RTX 3060 laptop: amdgpu bus id PCI:5:0:0"; }
    { ok = (nv amdAmpere).powerManagement.finegrained; msg = "Turing+ laptop: fine-grained power management"; }
    { ok = amdAmpere.services.switcherooControl.enable; msg = "hybrid: switcheroo-control for 'run on discrete GPU'"; }
    { ok = evaluates intelPascal && evaluates amdAmpere; msg = "hybrid laptops evaluate"; }
    { ok = !(nv intelTuringDesktop).prime.offload.enable; msg = "desktop with iGPU enabled: still no PRIME"; }
    # Kepler and older stay on nouveau.
    { ok = !(hasNvidia kepler); msg = "GTX 780 (Kepler): nouveau, no nvidia driver"; }
    { ok = !(safe kepler); msg = "Kepler: no safe-graphics entry needed"; }
    # Safety net.
    { ok = safe turingDesktop && !(hasNvidia (safeCfg turingDesktop)); msg = "NVIDIA machines get a safe-graphics boot entry without the driver"; }
    { ok = !(lib.any (lib.hasPrefix "nvidia") (safeCfg turingDesktop).boot.initrd.kernelModules); msg = "safe-graphics initrd has no nvidia module"; }
    # Machines without NVIDIA / without a report are untouched.
    { ok = !(hasNvidia plainIntel) && !(safe plainIntel) && !(hasWl plainIntel); msg = "plain Intel laptop: no nvidia, no wl"; }
    { ok = !(hasNvidia noReport) && !(hasWl noReport); msg = "no report: nothing hardware-specific"; }
    # Broadcom: wl only for chips the in-kernel drivers can't run.
    { ok = hasWl bcm4360; msg = "BCM4360: wl driver"; }
    { ok = lib.all (m: lib.elem m bcm4360.boot.blacklistedKernelModules) [ "b43" "bcma" "ssb" "brcmsmac" ]; msg = "BCM4360: conflicting drivers blacklisted"; }
    { ok = bcm4360.dawn.hardware.broadcomWl; msg = "BCM4360: dawn.hardware.broadcomWl set (drives the warning)"; }
    { ok = evaluates bcm4360; msg = "BCM4360 evaluates (insecure package permitted)"; }
    { ok = !(hasWl bcm43602); msg = "BCM43602: brcmfmac, no wl"; }
    # Apple.
    { ok = lib.elem "applespi" bcm4360.boot.initrd.kernelModules; msg = "Apple: applespi in initrd"; }
    { ok = bcm4360.hardware.facetimehd.enable; msg = "Apple FaceTime HD camera driver"; }
    { ok = !(plainIntel.hardware.facetimehd.enable); msg = "non-Apple: no facetimehd"; }
  ];
  failed = builtins.filter (c: !c.ok) checks;
in
assert lib.assertMsg (failed == [ ])
  "hardware checks failed: ${lib.concatMapStringsSep ", " (c: c.msg) failed}";
pkgs.runCommand "dawn-hardware-check" { } "echo ${toString (builtins.length checks)} checks passed > $out"

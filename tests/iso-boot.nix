# Boots the Dawn ISO (an instrumented copy of the same config) under UEFI (OVMF) and legacy
# BIOS (SeaBIOS): the live Plasma session starts and "Install Dawn" is on the desktop.
{ self, pkgs, nixpkgs }:
let
  lib = pkgs.lib;
  iso = (self.nixosConfigurations.iso.extendModules {
    modules = [ "${nixpkgs}/nixos/modules/testing/test-instrumentation.nix" ];
  }).config.system.build.isoImage;
  isoFile = "${iso}/iso/${self.nixosConfigurations.iso.config.image.baseName}.iso";
  qemu = "${pkgs.qemu_test}/bin/qemu-system-x86_64";
  start = uefi: lib.concatStringsSep " " ([
    qemu "-m 4096" "-smp 2" "-cdrom" isoFile
    "-netdev user,id=net0" "-device virtio-net-pci,netdev=net0"
  ] ++ lib.optionals uefi [
    "-drive if=pflash,format=raw,unit=0,readonly=on,file=${pkgs.OVMF.firmware}"
    "-drive if=pflash,format=raw,unit=1,readonly=on,file=${pkgs.OVMF.variables}"
  ]);
in
pkgs.testers.runNixOSTest {
  name = "dawn-iso-boot";
  nodes = { };
  testScript = ''
    def check(name, start_command):
        with subtest(name):
            m = create_machine(start_command, name=name)
            m.start()
            try:
                body(m, name)
            finally:
                m.crash()  # a failed check must not leave the VM running (driver hangs on cleanup)

    def body(m, name):
            m.wait_for_unit("display-manager.service", timeout=180)
            # The live user's Plasma session is up.
            m.wait_until_succeeds("pgrep -u nixos plasmashell", timeout=180)
            m.succeed("grep -qx 'Name=Install Dawn' /home/nixos/Desktop/calamares.desktop")
            # Calamares runs with Dawn's extensions (branding, patched NixOS job).
            m.succeed(
                "ext=$(grep -o '/nix/store/[a-z0-9]*-dawn-calamares-extensions-[^/:]*' "
                "$(readlink -f $(command -v calamares)) | head -1); "
                "grep -qx 'branding: dawn' $ext/etc/calamares/settings.conf"
            )
            m.succeed("grep -q 'Dawn' /etc/os-release")
            m.screenshot(name)

    check("uefi", "${start true}")
    check("bios", "${start false}")
  '';
}

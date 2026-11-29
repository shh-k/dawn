# VM test for the hardware detector: the real (patched) nixos-facter scans the VM, the report lands
# in /etc/nixos only on an installed machine, a rebuild is attempted (offline here, so it stays pending
# for the next boot), and a rescan of unchanged hardware touches nothing.
{ self, pkgs }:
pkgs.testers.runNixOSTest {
  name = "dawn-hardware-detect";
  node.pkgsReadOnly = false;

  nodes.machine = { ... }: {
    imports = [ self.nixosModules.default ];
    virtualisation.memorySize = 4096;
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    with subtest("live/uninstalled systems: no flake.nix, the detector stays out of the way"):
        machine.fail("test -e /etc/nixos/facter.json")
        machine.succeed("test \"$(systemctl show dawn-hardware-detect -p ConditionResult --value)\" = no")

    machine.succeed("echo '{ }' > /etc/nixos/flake.nix")

    with subtest("v1 machine without a report: scan, write facter.json, try the rebuild"):
        machine.succeed("systemctl start dawn-hardware-detect")
        machine.wait_until_succeeds("test -s /etc/nixos/facter.json", timeout=120)
        machine.succeed("grep -q '\"graphics_card\"' /etc/nixos/facter.json")
        machine.succeed("test \"$(stat -c %a /etc/nixos/facter.json)\" = 644")
        machine.succeed("test -e /var/lib/dawn/hardware-rebuild-pending")
        # Offline VM: the rebuild fails, stays pending, and asks for no restart.
        machine.wait_until_succeeds("systemctl show dawn-hardware-apply -p ActiveState --value | grep -qx failed", timeout=300)
        machine.succeed("test -e /var/lib/dawn/hardware-rebuild-pending")
        machine.fail("test -e /run/dawn/restart-needed")

    with subtest("same hardware: the report is left alone"):
        before = machine.succeed("stat -c %Y /etc/nixos/facter.json")
        machine.succeed("rm /var/lib/dawn/hardware-rebuild-pending; systemctl reset-failed dawn-hardware-apply")
        machine.succeed("systemctl start dawn-hardware-detect")
        machine.wait_until_succeeds("systemctl show dawn-hardware-detect -p ActiveState --value | grep -qx inactive", timeout=120)
        assert machine.succeed("stat -c %Y /etc/nixos/facter.json") == before
        machine.fail("test -e /var/lib/dawn/hardware-rebuild-pending")
        machine.succeed("test \"$(systemctl show dawn-hardware-apply -p ActiveState --value)\" = inactive")
  '';
}

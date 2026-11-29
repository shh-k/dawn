# VM test for modules/updates.nix, incl. Review Focus 4: an upgrade that can't reach GitHub
# fails quietly and leaves the running and booted system exactly as they were.
{ self, pkgs }:
pkgs.testers.runNixOSTest {
  name = "dawn-updates";
  node.pkgsReadOnly = false; # Dawn sets nixpkgs.config (see Task 2 ruling)

  nodes.machine = { ... }: {
    imports = [ self.nixosModules.default ];
    virtualisation.memorySize = 4096;
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")
    # What the installer writes (Task 9): a real file (not an /etc/static symlink) following Dawn's release branch.
    machine.succeed("""cat > /etc/nixos/flake.nix <<'EOF'
    {
      inputs.dawn.url = "github:shh-k/dawn/release";
      outputs = { dawn, ... }: {
        nixosConfigurations.dawn = dawn.lib.mkSystem { modules = [ ./configuration.nix ]; };
      };
    }
    EOF""")

    def upgrade_script():
        exe = machine.succeed("systemctl show nixos-upgrade -p ExecStart --value")
        path = next(w for w in exe.split() if w.startswith("path=")).split("=", 1)[1]
        return machine.succeed(f"cat {path}")

    with subtest("weekly upgrade follows /etc/nixos#dawn and applies at next boot"):
        script = upgrade_script()
        assert "/etc/nixos#dawn" in script, script
        assert " boot" in script, script
        machine.succeed("systemctl is-active nixos-upgrade.timer")

    with subtest("Flatpak apps update daily"):
        machine.succeed("systemctl is-active dawn-flatpak-update.timer")
        machine.succeed("systemctl cat dawn-flatpak-update.timer | grep -x 'OnCalendar=daily'")

    with subtest("offline upgrade fails and changes nothing"):
        before = machine.succeed("readlink /run/current-system; readlink -f /nix/var/nix/profiles/system")
        machine.fail("systemctl start nixos-upgrade.service")
        machine.succeed("systemctl is-failed nixos-upgrade.service")
        # failed because GitHub was unreachable, not for some other reason
        machine.succeed("journalctl -u nixos-upgrade.service | grep -i 'github'")
        after = machine.succeed("readlink /run/current-system; readlink -f /nix/var/nix/profiles/system")
        assert before == after, f"system changed: {before!r} -> {after!r}"
  '';
}

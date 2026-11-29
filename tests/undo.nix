# VM test for modules/undo.nix: the polkit action and the login notifier are installed.
{ self, pkgs }:
pkgs.testers.runNixOSTest {
  name = "dawn-undo";
  node.pkgsReadOnly = false; # Dawn sets nixpkgs.config (see Task 2 ruling)

  nodes.machine = { ... }: {
    imports = [ self.nixosModules.default ];
    virtualisation.memorySize = 4096;
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    with subtest("polkit knows the undo action"):
        machine.succeed("pkaction --action-id org.dawn.undo")
        machine.succeed("grep -q 'org.dawn.undo' /etc/polkit-1/rules.d/*.rules")

    with subtest("notifier runs in every graphical session"):
        machine.succeed("test -e /etc/systemd/user/dawn-undo-notifier.service")
        machine.succeed("test -e /etc/systemd/user/graphical-session.target.wants/dawn-undo-notifier.service")

    with subtest("both commands are on PATH"):
        machine.succeed("command -v dawn-undo && command -v dawn-undo-notifier")

    with subtest("the Restart button calls a qdbus that exists"):
        py = machine.succeed(
            "grep -oE '/nix/store/[A-Za-z0-9._+-]+/libexec/dawn-undo/dawn_undo.py' "
            "$(readlink -f $(command -v dawn-undo-notifier))").split()[0]
        q = machine.succeed(f"grep -oE '/nix/store/[A-Za-z0-9._+-]+/bin/qdbus[0-9]*' {py} || true").strip()
        assert q, "dawn_undo.py does not call qdbus by absolute path"
        machine.succeed(f"test -x {q}")
  '';
}

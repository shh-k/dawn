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
  '';
}

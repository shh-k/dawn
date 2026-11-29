# VM test for modules/welcome.nix: the welcome app opens on first login and stays away once
# setup is finished (the welcome-done marker exists).
{ self, pkgs }:
pkgs.testers.runNixOSTest {
  name = "dawn-welcome";
  node.pkgsReadOnly = false; # Dawn sets nixpkgs.config (see Task 2 ruling)

  nodes.machine = { ... }: {
    imports = [ self.nixosModules.default ];
    virtualisation.memorySize = 4096;
    virtualisation.cores = 2;
    users.users.demo = { isNormalUser = true; uid = 1000; password = "demo"; extraGroups = [ "wheel" ]; };
    services.displayManager.autoLogin = { enable = true; user = "demo"; };
    services.displayManager.defaultSession = "plasma";
  };

  testScript = ''
    def login():
        machine.wait_for_unit("display-manager.service")
        machine.wait_until_succeeds("pgrep -u demo plasmashell", timeout=180)

    with subtest("autostart entry and menu entry are installed"):
        machine.start()
        machine.succeed("grep -qx 'Exec=dawn-welcome --autostart' /etc/xdg/autostart/dawn-welcome.desktop")
        machine.succeed("grep -qx 'Name=Welcome & Look' "
                        "/run/current-system/sw/share/applications/org.dawn.welcome.desktop")

    with subtest("first login opens the welcome app"):
        login()
        machine.wait_until_succeeds("pgrep -u demo -f bin/.dawn-welcome-wrapped", timeout=120)
        machine.sleep(15)
        machine.screenshot("welcome")
        machine.succeed("pgrep -u demo -f bin/.dawn-welcome-wrapped")  # still running, didn't crash

    with subtest("after setup is finished, the next login does not open it"):
        machine.succeed("su - demo -c 'mkdir -p ~/.local/state/dawn && touch ~/.local/state/dawn/welcome-done'")
        machine.succeed("pkill -u demo -f bin/.dawn-welcome-wrapped")
        machine.succeed("systemctl restart display-manager")
        machine.wait_until_fails("pgrep -u demo -f bin/.dawn-welcome-wrapped", timeout=60)
        machine.sleep(10)
        login()
        machine.sleep(30)  # autostart has run by now
        machine.fail("pgrep -u demo -f bin/.dawn-welcome-wrapped")
  '';
}

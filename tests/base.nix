# VM test for modules/base.nix: desktop starts, App Store is rebranded, Flathub gets added,
# and the Flathub service retries (not fails) while the network is down (Review Focus 3).
{ self, pkgs }:
let
  # Minimal stand-in for flathub.flatpakrepo, served by `server` (the VM has no internet).
  repoFile = pkgs.writeTextDir "flathub.flatpakrepo" ''
    [Flatpak Repo]
    Title=Flathub
    Url=https://dl.flathub.org/repo/
  '';
in
pkgs.testers.runNixOSTest {
  name = "dawn-base";
  # Dawn sets nixpkgs.config (allowUnfree), so nodes need their own pkgs.
  node.pkgsReadOnly = false;

  nodes.machine = { ... }: {
    imports = [ self.nixosModules.default ];
    virtualisation.memorySize = 4096;
    virtualisation.cores = 2;
    # Test-only: point the Flathub service at the fake server, keep NM off the test link.
    dawn.flathubRepoUrl = "http://server/flathub.flatpakrepo";
    networking.networkmanager.unmanaged = [ "eth1" ];
    users.users.demo = { isNormalUser = true; password = "demo"; extraGroups = [ "wheel" ]; };
  };

  nodes.server = { ... }: {
    networking.firewall.allowedTCPPorts = [ 80 ];
    services.nginx = {
      enable = true;
      virtualHosts.server.root = repoFile;
    };
  };

  testScript = ''
    # Phase 1: server is off, so the repo file is unreachable ("network down").
    machine.start()
    machine.wait_for_unit("multi-user.target")   # offline boot must not hang on Flathub
    machine.wait_for_unit("display-manager.service")

    with subtest("Flathub service retries while offline, never fails"):
        machine.wait_until_succeeds(
            "systemctl show dawn-flathub -p SubState --value | grep -x auto-restart", timeout=120)
        state = machine.succeed("systemctl show dawn-flathub -p ActiveState --value").strip()
        assert state == "activating", f"expected activating, got {state}"
        machine.fail("systemctl is-failed --quiet dawn-flathub")
        restart = machine.succeed("systemctl show dawn-flathub -p Restart --value").strip()
        assert restart == "on-failure", f"Restart={restart}"

    with subtest("Flathub remote appears once the network is back"):
        server.start()
        server.wait_for_unit("nginx.service")
        server.wait_for_open_port(80)
        machine.wait_until_succeeds("flatpak remotes --system | grep -w flathub", timeout=120)
        machine.fail("systemctl is-failed --quiet dawn-flathub")

    with subtest("App Store is the only launcher named App Store"):
        n = machine.succeed(
            "grep -l '^Name=App Store$' /run/current-system/sw/share/applications/*.desktop | wc -l").strip()
        assert n == "1", f"expected 1 App Store launcher, got {n}"
        machine.succeed("grep -q '^GenericName=Install apps$' "
                        "/run/current-system/sw/share/applications/org.kde.discover.desktop")
        machine.fail("grep -q '^Name\\[' /run/current-system/sw/share/applications/org.kde.discover.desktop")

    with subtest("Flatpak polkit action exists and wheel may use it"):
        machine.succeed("pkaction --action-id org.freedesktop.Flatpak.app-install")
        machine.succeed("grep -q 'org.freedesktop.Flatpak' /etc/polkit-1/rules.d/*.rules")

    with subtest("Dawn wallpaper is installed and set as the default"):
        machine.succeed("test -s /run/current-system/sw/share/wallpapers/Dawn/contents/images/3840x2160.png")
        machine.succeed("grep -Rq 'wallpapers/Dawn' "
                        "/run/current-system/sw/share/plasma/shells/org.kde.plasma.desktop/contents/updates/")
  '';
}

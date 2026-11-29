# VM test for modules/looks.nix (Review Focus 5): applying a look, re-applying it, and switching
# back and forth always leaves exactly that look's panels, never duplicates.
{ self, pkgs }:
pkgs.testers.runNixOSTest {
  name = "dawn-looks";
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
    def as_demo(cmd):
        env = ("XDG_RUNTIME_DIR=/run/user/1000 WAYLAND_DISPLAY=wayland-0 "
               "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus")
        return machine.succeed(f"su - demo -c '{env} {cmd}'")

    def panels():
        return as_demo('qdbus org.kde.plasmashell /PlasmaShell evaluateScript "print(panels().length)"').strip()

    def apply(look):
        as_demo(f"plasma-apply-lookandfeel -a {look} --resetLayout")
        machine.sleep(5)  # let plasmashell finish rebuilding panels

    machine.wait_for_unit("display-manager.service")
    machine.wait_until_succeeds("pgrep -u demo plasmashell", timeout=180)
    machine.wait_until_succeeds(
        "su - demo -c 'DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus "
        "qdbus org.kde.plasmashell /PlasmaShell'", timeout=120)
    machine.sleep(10)

    with subtest("both looks are installed, Windows-style is the default"):
        listing = as_demo("plasma-apply-lookandfeel -l")
        assert "org.dawn.windows" in listing and "org.dawn.mac" in listing, listing
        assert panels() == "1", f"default layout has {panels()} panels"
        machine.screenshot("default")

    with subtest("windows look: one bottom panel"):
        apply("org.dawn.windows")
        assert panels() == "1", panels()
        machine.sleep(20)
        machine.screenshot("windows")

    with subtest("mac look: top bar + dock"):
        apply("org.dawn.mac")
        assert panels() == "2", panels()
        machine.sleep(20)
        machine.screenshot("mac")

    with subtest("mac look applied twice: still two panels"):
        apply("org.dawn.mac")
        assert panels() == "2", panels()

    with subtest("back to windows: one panel again"):
        apply("org.dawn.windows")
        assert panels() == "1", panels()

    with subtest("layout scripts ran without errors and set the Dawn wallpaper"):
        machine.fail("journalctl -b | grep -E 'failed to initialize layout|Error: (Reference|Type)Error'")
        wp = as_demo('qdbus org.kde.plasmashell /PlasmaShell evaluateScript '
                     '"var d = desktops()[0]; d.currentConfigGroup = [\\"Wallpaper\\", \\"org.kde.image\\", \\"General\\"]; print(d.readConfig(\\"Image\\"))"')
        assert "wallpapers/Dawn" in wp, wp
  '';
}

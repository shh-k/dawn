# VM test for modules/compat.nix: foreign binaries, AppImages, Windows fonts, 32-bit GL.
{ self, pkgs }:
let
  # A "downloaded from the internet" binary: generic FHS loader, no Nix rpath.
  foreign = pkgs.runCommand "foreign-hello" { nativeBuildInputs = [ pkgs.patchelf ]; } ''
    mkdir -p $out/bin
    cp ${pkgs.hello}/bin/hello $out/bin/hello
    chmod +w $out/bin/hello
    patchelf --set-interpreter /lib64/ld-linux-x86-64.so.2 --remove-rpath $out/bin/hello
  '';
in
pkgs.testers.runNixOSTest {
  name = "dawn-compat";
  node.pkgsReadOnly = false; # Dawn sets nixpkgs.config (see Task 2 ruling)

  nodes.machine = { ... }: {
    imports = [ self.nixosModules.default ];
    virtualisation.memorySize = 4096;
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")

    with subtest("a foreign Linux binary runs"):
        out = machine.succeed("${foreign}/bin/hello")
        assert "Hello, world!" in out, out

    with subtest("AppImages are registered with binfmt"):
        machine.succeed("test -e /proc/sys/fs/binfmt_misc/appimage_type_2")

    with subtest("Windows-compatible fonts are installed"):
        machine.succeed("fc-list | grep -i liberation")
        machine.succeed("fc-list | grep -i arial")

    with subtest("32-bit graphics drivers are present"):
        machine.succeed("test -e /run/opengl-driver-32")
  '';
}

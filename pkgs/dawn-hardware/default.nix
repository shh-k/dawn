# dawn-hardware: rescans at boot, rebuilds when the GPU/Wi-Fi/storage changed, offers a restart.
{ lib, stdenvNoCC, makeWrapper, python3, libnotify, kdePackages, callPackage }:
let facter = callPackage ../nixos-facter { }; in
stdenvNoCC.mkDerivation {
  pname = "dawn-hardware";
  version = "2.0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./dawn_hardware.py ./test_dawn_hardware.py ];
  };

  nativeBuildInputs = [ makeWrapper ];
  nativeCheckInputs = [ (python3.withPackages (p: [ p.pytest ])) ];
  doCheck = true;
  checkPhase = "python -m pytest -q -p no:cacheprovider";

  installPhase = ''
    install -Dm644 dawn_hardware.py $out/libexec/dawn-hardware/dawn_hardware.py
    substituteInPlace $out/libexec/dawn-hardware/dawn_hardware.py \
      --replace-fail 'QDBUS = "qdbus"' 'QDBUS = "${kdePackages.qttools}/bin/qdbus"' \
      --replace-fail 'FACTER = "nixos-facter"' 'FACTER = "${facter}/bin/nixos-facter"'
    makeWrapper ${python3}/bin/python3 $out/bin/dawn-hardware \
      --add-flags "$out/libexec/dawn-hardware/dawn_hardware.py" \
      --prefix PATH : ${lib.makeBinPath [ libnotify ]}
  '';

  passthru.facter = facter;
  meta.mainProgram = "dawn-hardware";
}

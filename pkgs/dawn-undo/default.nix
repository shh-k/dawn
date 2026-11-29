# dawn-undo (root) and dawn-undo-notifier (user): one-click rollback of the last system update.
{ lib, stdenvNoCC, makeWrapper, python3, libnotify, kdePackages, nix }:
stdenvNoCC.mkDerivation {
  pname = "dawn-undo";
  version = "1.0";
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./dawn_undo.py ./test_dawn_undo.py ];
  };

  nativeBuildInputs = [ makeWrapper ];
  nativeCheckInputs = [ (python3.withPackages (p: [ p.pytest ])) ];
  doCheck = true;
  checkPhase = "python -m pytest -q -p no:cacheprovider";

  installPhase = ''
    install -Dm644 dawn_undo.py $out/libexec/dawn-undo/dawn_undo.py
    substituteInPlace $out/libexec/dawn-undo/dawn_undo.py \
      --replace-fail 'QDBUS = "qdbus"' 'QDBUS = "${kdePackages.qttools}/bin/qdbus"'
    makeWrapper ${python3}/bin/python3 $out/bin/dawn-undo \
      --add-flags "$out/libexec/dawn-undo/dawn_undo.py undo" \
      --prefix PATH : ${lib.makeBinPath [ nix ]}
    makeWrapper ${python3}/bin/python3 $out/bin/dawn-undo-notifier \
      --add-flags "$out/libexec/dawn-undo/dawn_undo.py notify" \
      --prefix PATH : ${lib.makeBinPath [ libnotify ]}

    install -Dm644 /dev/stdin $out/share/polkit-1/actions/org.dawn.undo.policy <<'EOF'
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE policyconfig PUBLIC "-//freedesktop//DTD PolicyKit Policy Configuration 1.0//EN"
      "http://www.freedesktop.org/standards/PolicyKit/1/policyconfig.dtd">
    <policyconfig>
      <vendor>Dawn</vendor>
      <action id="org.dawn.undo">
        <description>Undo the last update</description>
        <message>Undoing the last update needs your password</message>
        <defaults>
          <allow_any>auth_admin_keep</allow_any>
          <allow_inactive>auth_admin_keep</allow_inactive>
          <allow_active>auth_admin_keep</allow_active>
        </defaults>
        <annotate key="org.freedesktop.policykit.exec.path">/run/current-system/sw/bin/dawn-undo</annotate>
      </action>
    </policyconfig>
    EOF
  '';

  meta.mainProgram = "dawn-undo";
}

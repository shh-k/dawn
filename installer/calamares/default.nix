# Dawn's Calamares: upstream calamares-nixos with Dawn's NixOS job, branding and wording.
#   dawnUrl: what the installed flake follows (github:shh-k/dawn/release)
#   dawnSrc: this Dawn source on the ISO; the install is built from it, so it is exactly what was tested
#   dawnFacter: nixos-facter binary that writes the installed system's hardware report
#
# Three layers, so a Dawn commit never recompiles Calamares:
#   patched    - Calamares compiled with Dawn's partition-page wording (depends on nothing Dawn-side)
#   extensions - calamares-nixos-extensions + Dawn's job/branding (cheap; depends on dawnSrc)
#   result     - a thin wrapper pointing `patched` at `extensions`, like upstream calamares-nixos
{
  python3,
  calamares,
  calamares-nixos-extensions,
  perl,
  makeWrapper,
  symlinkJoin,
  dawnUrl,
  dawnSrc,
  dawnFacter,
}:
let
  extensions = calamares-nixos-extensions.overrideAttrs (old: {
    pname = "dawn-calamares-extensions";
    patches = (old.patches or [ ]) ++ [ ./dawn.patch ];
    postInstall = (old.postInstall or "") + ''
      m=$out/lib/calamares/modules/nixos
      cp ${./dawn_install.py} $m/dawn_install.py
      cp ${../../templates/installed/flake.nix} $m/installed-flake.nix
      substituteInPlace $m/main.py \
        --replace-fail @DAWN_MODULE_DIR@ $m \
        --replace-fail @DAWN_URL@ ${dawnUrl} \
        --replace-fail @DAWN_SRC@ ${dawnSrc} \
        --replace-fail @DAWN_FACTER@ ${dawnFacter}

      # No desktop chooser and no unfree page (Dawn decides both); Dawn branding.
      substituteInPlace $out/etc/calamares/settings.conf \
        --replace-fail "  - packagechooser"$'\n' "" \
        --replace-fail "  - notesqml@unfree"$'\n' "" \
        --replace-fail "branding: nixos" "branding: dawn"
      cp -r ${./branding/dawn} $out/share/calamares/branding/dawn
    '';

    # Unit tests + the built main.py under a stand-in libcalamares (Review Focus 1).
    doInstallCheck = true;
    nativeInstallCheckInputs = [ (python3.withPackages (p: [ p.pytest ])) ];
    installCheckPhase = ''
      runHook preInstallCheck
      t=$(mktemp -d)
      mkdir -p $t/installer/calamares $t/templates/installed
      cp ${./test_dawn_install.py} $t/installer/calamares/test_dawn_install.py
      cp ${./test_main_patched.py} $t/installer/calamares/test_main_patched.py
      cp ${../../templates/installed/flake.nix} $t/templates/installed/flake.nix
      PYTHONPATH=$out/lib/calamares/modules/nixos \
      DAWN_MAIN=$out/lib/calamares/modules/nixos/main.py \
        python -m pytest -q -p no:cacheprovider $t/installer/calamares
      runHook postInstallCheck
    '';
  });

  # The partition page's wording is compiled into Calamares, so it is changed in the source.
  # Non-English locales show this English text (the new strings have no translations).
  patched = calamares.overrideAttrs (old: {
    pname = "calamares-dawn-wording";
    nativeBuildInputs = old.nativeBuildInputs ++ [ perl ];
    postPatch = (old.postPatch or "") + ''
      f=src/modules/partition/gui/ChoicePage.cpp
      perl -0pi -e 's{"This will <font color=\\"red\\">delete</font> all data "\s*"currently present on the selected storage device\." \)}{"This erases everything on %1." ).arg( m_drivesCombo->currentText().toHtmlEscaped() )}g' $f
      perl -0pi -e 's{"The installer will shrink a partition to make room for %1\." \)}{"The installer will shrink a partition to make room for %1.<br/><br/>If Windows uses BitLocker, write down your recovery key first: Windows may ask for it the next time it starts." )}g' $f
      erase=$(grep -c "This erases everything on %1" $f || true)
      along=$(grep -c "If Windows uses BitLocker" $f || true)
      if [ "$erase" -lt 3 ] || [ "$along" -lt 3 ]; then
        echo "Dawn wording patch did not apply (erase=$erase alongside=$along)"; exit 1
      fi
    '';
  });
in
symlinkJoin {
  name = "dawn-calamares-${calamares.version}";
  paths = [ patched ];
  nativeBuildInputs = [ makeWrapper ];
  postBuild = ''
    rm $out/bin/calamares
    makeWrapper ${patched}/bin/calamares $out/bin/calamares \
      --prefix XDG_DATA_DIRS : ${extensions}/share \
      --prefix XDG_CONFIG_DIRS : ${extensions}/etc \
      --add-flags --xdg-config

    desktop=$out/share/applications/calamares.desktop
    rm $desktop
    sed -e 's/^Name=Install System$/Name=Install Dawn/' \
        -e '/^Name\[/d; /^GenericName\[/d; /^Icon\[/d' \
        ${patched}/share/applications/calamares.desktop > $desktop
    grep -qx "Name=Install Dawn" $desktop

    policy=$out/share/polkit-1/actions/io.calamares.calamares.policy
    rm $policy
    sed "s|${patched}/bin/calamares|$out/bin/calamares|" \
      ${patched}/share/polkit-1/actions/io.calamares.calamares.policy > $policy
    grep -q "$out/bin/calamares" $policy
  '';
  passthru = { inherit extensions patched; };
  meta = calamares.meta // { mainProgram = "calamares"; };
}

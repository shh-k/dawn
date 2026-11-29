# dawn-welcome: first-login look and app picker (PySide6 + Kirigami).
{ lib, python3Packages, qt6, kdePackages, networkmanager, flatpak, dawnReleaseNotes ? ../../whatsnew.json }:
python3Packages.buildPythonApplication {
  pname = "dawn-welcome";
  version = "2.0";
  pyproject = true;
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [ ./pyproject.toml ./dawn_welcome ./tests ];
  };

  build-system = [ python3Packages.setuptools ];
  dependencies = [ python3Packages.pyside6 ];
  nativeBuildInputs = [ qt6.wrapQtAppsHook ];
  buildInputs = [
    qt6.qtbase qt6.qtdeclarative qt6.qtwayland
    kdePackages.kirigami kdePackages.qqc2-desktop-style
  ];
  nativeCheckInputs = [ python3Packages.pytestCheckHook ];

  # Qt wrapper args go on the Python entry point (not the inner .py files).
  dontWrapQtApps = true;
  preFixup = ''
    makeWrapperArgs+=("''${qtWrapperArgs[@]}" --suffix PATH : ${lib.makeBinPath [
      networkmanager flatpak kdePackages.plasma-workspace kdePackages.kconfig kdePackages.qttools
    ]})
  '';

  postInstall = ''
    install -Dm644 ${dawnReleaseNotes} $out/share/dawn/whatsnew.json
    substituteInPlace $out/${python3Packages.python.sitePackages}/dawn_welcome/whatsnew.py \
      --replace-fail '"@notes@"' "\"$out/share/dawn/whatsnew.json\""
    install -Dm644 /dev/stdin $out/share/applications/org.dawn.whatsnew.desktop <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=What's New in Dawn
    GenericName=What each update changed
    Exec=dawn-whatsnew
    Icon=dawn
    Categories=System;
    EOF
    install -Dm644 /dev/stdin $out/share/applications/org.dawn.welcome.desktop <<'EOF'
    [Desktop Entry]
    Type=Application
    Name=Welcome & Look
    GenericName=Change your look and add apps
    Exec=dawn-welcome
    Icon=dawn
    Categories=Settings;
    EOF
  '';

  meta.mainProgram = "dawn-welcome";
}

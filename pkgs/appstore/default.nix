# Discover, renamed "App Store" for people who have never heard of KDE: in the menu, the window
# title, the About page and the tray icon. Same desktop-file name (org.kde.discover.desktop) so
# launchers and favourites keep working. The rebuilt Discover comes from Dawn's binary cache.
{ symlinkJoin, kdePackages }:
let
  discover = kdePackages.discover.overrideAttrs (old: {
    # The title is i18n("Discover") in main.cpp (About/window title) and DiscoverObject.cpp (tray).
    # Fail the build if a Discover update moves them, rather than silently shipping "Discover".
    postPatch = (old.postPatch or "") + ''
      hits=$(grep -o 'i18n("Discover")' discover/main.cpp discover/DiscoverObject.cpp | wc -l)
      if [ "$hits" -lt 3 ]; then
        echo "dawn-appstore: expected >= 3 i18n(\"Discover\") titles, found $hits" >&2
        exit 1
      fi
      sed -i 's/i18n("Discover")/i18n("App Store")/g' discover/main.cpp discover/DiscoverObject.cpp
    '';
  });
in
symlinkJoin {
  name = "dawn-appstore";
  paths = [ discover ];
  postBuild = ''
    f=share/applications/org.kde.discover.desktop
    src=$(readlink -f $out/$f)
    rm $out/$f
    # Drop translated names so every language shows the same plain label.
    sed -e 's/^Name=.*/Name=App Store/' \
        -e 's/^GenericName=.*/GenericName=Install apps/' \
        -e '/^Name\[/d' -e '/^GenericName\[/d' \
        "$src" > $out/$f
  '';
}

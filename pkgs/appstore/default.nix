# Discover, renamed "App Store" for people who have never heard of KDE.
# Same desktop-file name (org.kde.discover.desktop) so launchers and favourites keep working.
{ symlinkJoin, kdePackages }:
symlinkJoin {
  name = "dawn-appstore";
  paths = [ kdePackages.discover ];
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

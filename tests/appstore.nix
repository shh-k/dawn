# The App Store is Discover with its own name in the window title, About page and tray icon,
# not only in the menu. Checks the built binary and the menu entry.
{ pkgs }:
let appstore = pkgs.callPackage ../pkgs/appstore { }; in
pkgs.runCommand "dawn-appstore-check" { } ''
  # plasma-discover is a Qt wrapper; the real program is .plasma-discover-wrapped.
  grep -aq 'App Store' ${appstore}/bin/.plasma-discover-wrapped || { echo "binary has no 'App Store' title"; exit 1; }
  grep -qx 'Name=App Store' ${appstore}/share/applications/org.kde.discover.desktop || { echo "menu entry not renamed"; exit 1; }
  touch $out
''

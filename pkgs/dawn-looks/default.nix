# Dawn's two desktop looks (Plasma global themes) and the Dawn icon.
{ runCommand }:
runCommand "dawn-looks" { } ''
  lnf=$out/share/plasma/look-and-feel
  mkdir -p $lnf
  for look in org.dawn.windows org.dawn.mac; do
    cp -r ${./.}/$look $lnf/$look
    chmod -R u+w $lnf/$look
    js=$lnf/$look/contents/layouts/org.kde.plasma.desktop-layout.js
    cat ${./common.js} $js > $js.new && mv $js.new $js
  done
  install -Dm644 ${./icons/dawn.svg} $out/share/icons/hicolor/scalable/apps/dawn.svg
''

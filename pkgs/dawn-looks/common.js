// Shared by both Dawn layouts (concatenated in front of each layout script at build time).
var dawnLaunchers = [
  "applications:org.mozilla.firefox.desktop",
  "applications:org.kde.dolphin.desktop",
  "applications:org.kde.discover.desktop"
].join(",");

function dawnTasks(panel) {
  var tasks = panel.addWidget("org.kde.plasma.icontasks");
  tasks.currentConfigGroup = ["General"];
  tasks.writeConfig("launchers", dawnLaunchers);
  return tasks;
}

function dawnWallpaper() {
  desktops().forEach(function (d) {
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///run/current-system/sw/share/wallpapers/Dawn/");
  });
}

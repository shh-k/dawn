# First-login welcome: pick a look, connect Wi-Fi, choose apps. Reopen any time from the menu
# ("Welcome & Look"); autostart stops once setup is finished.
{ pkgs, ... }:
let
  welcome = pkgs.callPackage ../pkgs/dawn-welcome { };
in
{
  environment.systemPackages = [ welcome ];
  # The update notifier reads the booted system's release notes ("Dawn updated to X").
  environment.pathsToLink = [ "/share/dawn" ];
  environment.etc."xdg/autostart/dawn-welcome.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Welcome to Dawn
    Exec=dawn-welcome --autostart
    Icon=dawn
    NoDisplay=true
    X-KDE-autostart-phase=2
  '';
}

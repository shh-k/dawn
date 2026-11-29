# Dawn's "Windows style" and "Mac style" desktop looks; Windows style is the default.
{ pkgs, ... }:
{
  environment.systemPackages = [ (pkgs.callPackage ../pkgs/dawn-looks { }) ];
  environment.pathsToLink = [ "/share/plasma" ];

  environment.etc."xdg/kdeglobals".text = ''
    [KDE]
    LookAndFeelPackage=org.dawn.windows
  '';
}

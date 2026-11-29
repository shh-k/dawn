# "Your computer updated — Undo?" after each update, and the root helper that does the rollback.
{ pkgs, ... }:
let
  undo = pkgs.callPackage ../pkgs/dawn-undo { };
in
{
  environment.systemPackages = [ undo ];

  # The main user (wheel, sitting at the machine) can undo without a password.
  security.polkit.extraConfig = ''
    polkit.addRule(function (action, subject) {
      if (action.id == "org.dawn.undo" &&
          subject.local && subject.active && subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
    });
  '';

  # Type=exec, not oneshot: notify-send -w waits for a click, and a oneshot would hold
  # graphical-session.target (and everything ordered after it) until the user answered.
  systemd.user.services.dawn-undo-notifier = {
    description = "Offer to undo the last system update";
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    serviceConfig = { Type = "exec"; ExecStart = "${undo}/bin/dawn-undo-notifier"; };
  };
}

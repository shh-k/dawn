# The everyday desktop: Plasma, sound, printing, Bluetooth, firmware, and Flathub as the App Store.
{ config, lib, pkgs, ... }:
let
  appstore = pkgs.callPackage ../pkgs/appstore { };

  wallpaper = pkgs.runCommand "dawn-wallpaper" { } ''
    dir=$out/share/wallpapers/Dawn
    mkdir -p $dir/contents/images
    cp ${../assets/wallpaper.png} $dir/contents/images/3840x2160.png
    cat > $dir/metadata.json <<'EOF'
    { "KPlugin": { "Id": "Dawn", "Name": "Dawn", "License": "CC-BY-SA-4.0" } }
    EOF
    # Plasma runs each update script once per user: set Dawn as the wallpaper on first login.
    up=$out/share/plasma/shells/org.kde.plasma.desktop/contents/updates
    mkdir -p $up
    cat > $up/dawn-wallpaper.js <<'EOF'
    desktops().forEach(function (d) {
      d.wallpaperPlugin = "org.kde.image";
      d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
      d.writeConfig("Image", "file:///run/current-system/sw/share/wallpapers/Dawn/");
    });
    EOF
  '';
in
{
  options.dawn.flathubRepoUrl = lib.mkOption {
    type = lib.types.str;
    default = "https://dl.flathub.org/repo/flathub.flatpakrepo";
    internal = true;
    description = "Where dawn-flathub fetches the Flathub repo file (overridden in tests).";
  };

  config = {
    # Dawn's binary cache: what Dawn builds itself (App Store, NVIDIA drivers for the current kernel,
    # Dawn's tools) is downloaded instead of compiled on each machine. cache.nixos.org stays first.
    # The short timeout means an unreachable cache costs seconds, then Nix just builds it.
    nix.settings.substituters = [ "https://shh-k.cachix.org" ];
    nix.settings.trusted-public-keys = [ "shh-k.cachix.org-1:3Sdd3TEwhbKHhHjgWsXxzezvsAa5bm+0aU5R6qjcJDg=" ];
    nix.settings.connect-timeout = 5;

    # Desktop
    services.desktopManager.plasma6.enable = true;
    services.displayManager.sddm = { enable = true; wayland.enable = true; };
    environment.plasma6.excludePackages = [ pkgs.kdePackages.discover ];
    environment.systemPackages = [ appstore wallpaper ];
    environment.pathsToLink = [ "/share/wallpapers" "/share/plasma" ];

    # Hardware and everyday services
    networking.networkmanager.enable = true;
    security.rtkit.enable = true;
    services.pulseaudio.enable = false;
    services.pipewire = { enable = true; alsa.enable = true; pulse.enable = true; };
    services.printing.enable = true;
    services.avahi = { enable = true; nssmdns4 = true; openFirewall = true; };
    hardware.bluetooth.enable = true;
    services.fwupd.enable = true;
    hardware.enableRedistributableFirmware = true;

    # Apps come from Flathub
    services.flatpak.enable = true;

    # Adds Flathub once. Type=exec (not oneshot) so an offline first boot doesn't hold
    # multi-user.target open; Restart=on-failure keeps retrying every 30 s until online.
    systemd.services.dawn-flathub = {
      description = "Add Flathub as an app source";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      startLimitIntervalSec = 0;
      path = [ pkgs.flatpak pkgs.gnugrep ];
      script = ''
        flatpak remotes --system --columns=name | grep -qx flathub && exit 0
        flatpak remote-add --system --if-not-exists flathub ${lib.escapeShellArg config.dawn.flathubRepoUrl}
      '';
      serviceConfig = { Type = "exec"; Restart = "on-failure"; RestartSec = 30; };
    };

    # People in "wheel" (the main user) install apps without a password prompt.
    security.polkit.extraConfig = ''
      polkit.addRule(function (action, subject) {
        if (action.id.indexOf("org.freedesktop.Flatpak.") == 0 &&
            subject.local && subject.active && subject.isInGroup("wheel")) {
          return polkit.Result.YES;
        }
      });
    '';
  };
}

# Run things from the wider Linux world: downloaded binaries, AppImages, Windows documents' fonts, games.
{ pkgs, ... }:
{
  # Generic Linux binaries find a loader at /lib64 and these libraries.
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc glib gtk3 nss nspr
      libx11 libxext libxrender libxrandr libxi libxcursor libxfixes libxcomposite
      libxdamage libxtst libxscrnsaver libxcb
      libxkbcommon wayland alsa-lib libpulseaudio libGL vulkan-loader
      openssl curl zlib fontconfig freetype dbus expat libdrm mesa
    ];
  };

  programs.appimage = { enable = true; binfmt = true; };

  fonts.packages = with pkgs; [ liberation_ttf corefonts noto-fonts noto-fonts-color-emoji ];

  hardware.graphics = { enable = true; enable32Bit = true; };
}

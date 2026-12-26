{
  flake.modules.homeManager.media =
    { lib, pkgs, ... }:
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      home.packages = with pkgs; [
        # https://github.com/NixOS/nixpkgs/issues/429268
        # darktable
        gimp
        inkscape
        kdePackages.kdenlive
        libation
        subsurface
        transmission_4-gtk
        vlc
      ];

      programs.obs-studio = {
        enable = true;
        plugins = with pkgs.obs-studio-plugins; [ input-overlay ];
      };
    };
}

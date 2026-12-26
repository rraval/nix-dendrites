{
  flake.modules.homeManager.documents =
    { lib, pkgs, ... }:
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      home.packages = with pkgs; [
        calibre
        corefonts
        kdePackages.okular
        libreoffice
        obsidian
        vista-fonts
      ];
    };
}

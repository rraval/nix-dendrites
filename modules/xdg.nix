{
  flake.modules.homeManager.xdg =
    { lib, pkgs, ... }:
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      xdg.userDirs = {
        enable = true;
        setSessionVariables = true;
        desktop = "$HOME";
        documents = "$HOME";
        download = "$HOME/download";
        music = "$HOME";
        pictures = "$HOME";
        publicShare = "$HOME";
        templates = "$HOME";
        videos = "$HOME";
      };
    };
}

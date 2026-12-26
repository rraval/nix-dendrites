{
  flake.modules.homeManager.window-management =
    { lib, pkgs, ... }:
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      programs.rofi = {
        enable = true;
        theme = "glue_pro_blue";
        settings = {
          modi = "drun,window,ssh";
          terminal = "${pkgs.kitty}/bin/kitty";
        };
      };
    };
}

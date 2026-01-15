{
  flake.modules.homeManager.window-management =
    { pkgs, ... }:
    {
      xdg.configFile."aerospace/aerospace.toml" = {
        enable = pkgs.stdenv.isDarwin;
        source = ./aerospace.toml;
      };
    };
}

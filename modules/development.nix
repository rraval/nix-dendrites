{
  flake.modules.homeManager.development =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        devbox
        just
      ];

      programs.direnv.enable = true;
    };
}

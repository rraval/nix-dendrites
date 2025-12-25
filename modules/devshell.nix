{
  flake.modules.homeManager.devshell =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        devbox
        just
      ];

      programs.direnv.enable = true;
    };
}

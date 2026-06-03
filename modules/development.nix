{
  flake.modules.homeManager.development =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        azure-cli
        devbox
        just
      ];

      programs.direnv.enable = true;
    };
}

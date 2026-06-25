{
  flake.modules.homeManager.development =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        azure-cli
        devbox
        fnm
        just
      ];

      programs.direnv.enable = true;

      programs.fish.interactiveShellInit = ''
        fnm env --use-on-cd --shell fish | source
      '';
    };
}

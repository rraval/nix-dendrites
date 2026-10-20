{
  flake.modules.homeManager.development =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        azure-cli
        devbox
        fnm
        just
        kubectl
        kubelogin
        kubernetes-helm
        uv
        wrangler
      ];

      programs.direnv.enable = true;

      programs.fish.interactiveShellInit = ''
        fnm env --use-on-cd --shell fish | source
      '';
    };
}

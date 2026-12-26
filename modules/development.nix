{
  flake.modules.homeManager.development =
    { lib, pkgs, ... }:
    {
      home.packages =
        with pkgs;
        [
          azure-cli
          devbox
          fnm
          just
          libfaketime
          nix-inspect
          kubectl
          kubelogin
          kubernetes-helm
          uv
          wrangler
        ]
        ++ lib.optionals stdenv.hostPlatform.isLinux [
          # The node binaries that fnm downloads do not run on NixOS.
          nodejs
          lens
          vscode-fhs
        ];

      programs.direnv = {
        enable = true;
        nix-direnv.enable = true;
      };

      programs.fish.interactiveShellInit = ''
        fnm env --use-on-cd --shell fish | source
      '';
    };
}

{
  flake.modules.nixos.nix =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      nixpkgs.config.allowUnfree = true;

      nix = {
        settings.allowed-users = lib.attrNames (
          lib.filterAttrs (_: user: user.isNormalUser) config.users.users
        );
        package = pkgs.nixVersions.latest;
        # extra-nix.conf holds secrets like GitHub access tokens, see README.md
        extraOptions = ''
          experimental-features = nix-command flakes
          !include /etc/nix/extra-nix.conf
        '';
      };
    };
}

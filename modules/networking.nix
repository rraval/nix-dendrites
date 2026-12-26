{
  flake.modules.nixos.networking =
    { config, lib, ... }:
    {
      networking = {
        # global useDHCP is deprecated, don't use it
        useDHCP = false;

        networkmanager.enable = true;

        firewall.allowedTCPPorts = [
          # for VLC Chromecast integration, see
          # https://github.com/NixOS/nixpkgs/blob/c207be6/pkgs/applications/video/vlc/default.nix#L20
          8010

          # HTTP servers for local development
          8888
        ];
        firewall.allowedUDPPortRanges = [
          {
            from = 32768;
            to = 60999;
          }
        ];
      };

      services.tailscale.enable = true;
      programs.wireshark.enable = true;

      users.groups =
        let
          members = lib.attrNames (lib.filterAttrs (_: user: user.isNormalUser) config.users.users);
        in
        {
          networkmanager.members = members;
          wireshark.members = members;
        };
    };

  flake.modules.homeManager.networking =
    { lib, pkgs, ... }:
    {
      home.packages =
        with pkgs;
        [
          dig
          trippy
        ]
        ++ lib.optionals stdenv.hostPlatform.isLinux [
          wireshark
        ];
    };
}

{
  flake.modules.homeManager.music =
    { lib, pkgs, ... }:
    {
      home.packages =
        with pkgs;
        [
          musescore
        ]
        ++ lib.optionals stdenv.hostPlatform.isLinux [
          audacity
          spotify
        ];
    };
}

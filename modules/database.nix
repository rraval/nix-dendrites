{
  flake.modules.homeManager.database =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        pgformatter
        postgresql
      ];
    };
}

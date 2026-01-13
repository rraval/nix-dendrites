{
  flake.modules.homeManager.data-manipulation =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        visidata
      ];
    };
}

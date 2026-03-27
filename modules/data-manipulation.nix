{
  flake.modules.homeManager.data-manipulation =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        jupyter
        python313Packages.markitdown
        visidata
      ];
    };
}

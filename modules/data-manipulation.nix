{
  flake.modules.homeManager.data-manipulation =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        # tests fail
        # jupyter
        python313Packages.markitdown
        visidata
      ];
    };
}

{
  flake.modules.homeManager.shell = { pkgs, ... }: {
    programs.starship = {
      enable = true;
    };

    xdg.configFile."fish/conf.d/50_starship.fish".text = ''
      ${pkgs.starship}/bin/starship init fish | source
    '';

    xdg.configFile."kitty/kitty.conf".text = ''
      shell fish
    '';
  };
}

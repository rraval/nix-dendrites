{
  flake.modules.homeManager.shell =
    { pkgs, ... }:
    {
      programs.fish = {
        enable = true;
        interactiveShellInit = ''
          set -x SHELL (status fish-path)
        '';
      };

      # Autoloaded by fish. To iterate, edit and `source` a file directly.
      xdg.configFile."fish/functions" = {
        source = ./functions;
        recursive = true;
      };

      services.gpg-agent.enableFishIntegration = true;

      programs.starship = {
        enable = true;
        enableFishIntegration = true;
      };

      programs.zoxide = {
        enable = true;
        enableFishIntegration = true;
      };

      xdg.configFile."starship.toml".text = ''
        "$schema" = 'https://starship.rs/config-schema.json'

        palette = "nightfox"

        # https://github.com/EdenEast/nightfox.nvim/blob/main/extra/nightfox/starship.toml
        [palettes.nightfox]
        red = "#c94f6d"
        green = "#81b29a"
        purple = "#9d79d6"
        yellow = "#dbc074"
        os_bg = "#71839b"
        os_fg = "#131a24"
        dir_bg = "#81b29a"
        dir_fg = "#192330"
        git_bg = "#dbc074"
        git_fg = "#212e3f"
        lang_bg = "#719cd6"
        lang_fg = "#29394f"
      '';
    };
}

{
  flake.modules.homeManager.shell =
    { pkgs, config, ... }:
    {
      programs.fish = {
        enable = true;
        interactiveShellInit = ''
          set -x SHELL (status fish-path)

          function m --description 'Make a directory and cd into it'
            mkdir -p -- $argv[1] && z $argv[1]
          end

          function w --description 'Start a new work project'
            m ~/w/$(date +'%m%d')_$argv[1]
          end

          function rmd --description 'Remove current working directory'
            set -l dir $(pwd)
            cd ..

            read -l -p "echo -n 'Delete $dir [y/N]: '" confirm
            switch $confirm
              case Y y
                rm -rf -- "$dir"
              case '*'
                echo "Aborted."
            end
          end
        '';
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

      xdg.configFile."kitty/kitty.conf".text = ''
        shell ${config.programs.fish.package}/bin/fish

        macos_option_as_alt yes
        map kitty_mod+enter new_window_with_cwd

        # The kitty keyboard protocol exempts enter/tab/backspace from its
        # disambiguation, so shift+enter is otherwise byte identical to a plain
        # enter. Emit the CSI-u forms explicitly; neovim parses these as
        # <S-CR> / <C-CR>.
        map shift+enter send_text all \x1b[13;2u
        map ctrl+enter send_text all \x1b[13;5u

        # Nightfox colors for Kitty
        ## name: nightfox
        ## upstream: https://github.com/edeneast/nightfox.nvim/raw/main/extra/nightfox/kitty.conf

        background #192330
        foreground #cdcecf
        selection_background #2b3b51
        selection_foreground #cdcecf
        cursor_text_color #192330
        url_color #81b29a

        # Cursor
        # uncomment for reverse background
        # cursor none
        cursor #cdcecf

        # Border
        active_border_color #719cd6
        inactive_border_color #39506d
        bell_border_color #f4a261

        # Tabs
        active_tab_background #719cd6
        active_tab_foreground #131a24
        inactive_tab_background #2b3b51
        inactive_tab_foreground #738091

        # normal
        color0 #393b44
        color1 #c94f6d
        color2 #81b29a
        color3 #dbc074
        color4 #719cd6
        color5 #9d79d6
        color6 #63cdcf
        color7 #dfdfe0

        # bright
        color8 #575860
        color9 #d16983
        color10 #8ebaa4
        color11 #e0c989
        color12 #86abdc
        color13 #baa1e2
        color14 #7ad5d6
        color15 #e4e4e5

        # extended colors
        color16 #f4a261
        color17 #d67ad2
      '';

      xdg.configFile."kitty/quick-access-terminal.conf".text = ''
        lines 50
        background_opacity 0.95
      '';
    };
}

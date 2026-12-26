{
  flake.modules.homeManager.shell =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # On macOS the app is installed outside of Nix.
      home.packages = lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.kitty;

      xdg.configFile."kitty/kitty.conf".text = ''
        shell ${config.programs.fish.package}/bin/fish

        macos_option_as_alt yes
        map kitty_mod+enter new_window_with_cwd

        # Open new tabs in the cwd of the focused window.
        map kitty_mod+t new_tab_with_cwd
        map cmd+t new_tab_with_cwd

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
      ''
      + lib.optionalString pkgs.stdenv.hostPlatform.isLinux ''

        # Carried over from the wezterm config this replaced on Linux
        font_size 10.0
        enable_audio_bell no
        update_check_interval 0
        focus_follows_mouse yes
        scrollback_lines 10000
        copy_on_select yes
        map shift+up scroll_to_prompt -1
        map shift+down scroll_to_prompt 1
        # Plain click only selects, ctrl+click opens links
        mouse_map left click ungrabbed mouse_handle_click selection prompt
        mouse_map ctrl+left click ungrabbed mouse_handle_click link
      '';

      xdg.configFile."kitty/quick-access-terminal.conf".text = ''
        lines 50
        background_opacity 0.95
      '';
    };
}

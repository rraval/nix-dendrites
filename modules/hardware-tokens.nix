{
  flake.modules.nixos.hardware-tokens = {
    services.pcscd.enable = true;
  };

  flake.modules.homeManager.hardware-tokens =
    { config, pkgs, ... }:
    {
      assertions = [
        {
          assertion = config.services.gpg-agent.pinentry.package != null;
          message = ''
            The dendrites hardware-tokens module needs a pinentry program, otherwise
            gpg-agent cannot ask for PINs. Import the dendrites pass module, which
            picks one, or set:

              services.gpg-agent.pinentry.package = pkgs.<pinentry package>;
          '';
        }
      ];

      home.packages = with pkgs; [
        yubikey-manager
      ];

      programs.gpg = {
        enable = true;

        settings = {
          keyserver = "hkps://keys.openpgp.org";
        };

        # Use PC/SC to talk to smartcards
        # https://ludovicrousseau.blogspot.com/2019/06/gnupg-and-pcsc-conflicts.html
        scdaemonSettings.disable-ccid = true;
      };

      # The pass module picks the pinentry. Only one module can, since Nix rejects
      # a package that is defined twice.
      services.gpg-agent =
        let
          hour_in_seconds = 60 * 60;
        in
        {
          enable = true;
          enableSshSupport = true;
          enableExtraSocket = true;
          defaultCacheTtl = hour_in_seconds;
          maxCacheTtl = 2 * hour_in_seconds;
          defaultCacheTtlSsh = 4 * hour_in_seconds;
          maxCacheTtlSsh = 12 * hour_in_seconds;
          extraConfig = ''
            auto-expand-secmem 0x30000
          '';
        };
    };
}

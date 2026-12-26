{
  flake.modules.homeManager.pass =
    { lib, pkgs, ... }:
    {
      programs.password-store = {
        enable = true;
        package = pkgs.pass.withExtensions (exts: [ exts.pass-otp ]);
        # Use the upstream location of ~/.password-store. Left undefined, Home
        # Manager picks a different one for `home.stateVersion` before 25.11.
        settings = { };
      };

      programs.gpg.enable = true;
      services.gpg-agent = {
        enable = true;
        pinentry.package = lib.mkDefault (
          if pkgs.stdenv.hostPlatform.isDarwin then pkgs.pinentry_mac else pkgs.pinentry-qt
        );
      };
    };
}

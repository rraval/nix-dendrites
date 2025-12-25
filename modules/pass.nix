{
  flake.modules.homeManager.pass =
    { pkgs, ... }:
    {
      programs.password-store = {
        enable = true;
        package = pkgs.pass.withExtensions (exts: [ exts.pass-otp ]);
      };

      programs.gpg.enable = true;
      services.gpg-agent = {
        enable = true;
        pinentry.package = pkgs.pinentry_mac;
      };
    };
}

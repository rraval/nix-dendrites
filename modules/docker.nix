{
  flake.modules.nixos.docker =
    { config, lib, ... }:
    {
      virtualisation.docker.enable = true;

      users.groups.docker.members = lib.attrNames (
        lib.filterAttrs (_: user: user.isNormalUser) config.users.users
      );
    };
}

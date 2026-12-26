{
  flake.modules.nixos.audio =
    { config, lib, ... }:
    {
      users.groups.audio.members = lib.attrNames (
        lib.filterAttrs (_: user: user.isNormalUser) config.users.users
      );
    };
}

{
  # Encrypted disks and mount options are left to the host, using
  # `boot.initrd.luks.devices` and `fileSystems`.
  flake.modules.nixos.boot = {
    boot.loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };
}

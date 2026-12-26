{
  flake.modules.nixos.hardware =
    { lib, ... }:
    {
      hardware.enableRedistributableFirmware = true;
      powerManagement.cpuFreqGovernor = lib.mkDefault "ondemand";
    };
}

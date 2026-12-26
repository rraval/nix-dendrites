{
  flake.modules.homeManager.ssh =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    # Linux only: on macOS this would take over an existing ~/.ssh/config.
    lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
        settings."*" = {
          UserKnownHostsFile = "${config.home.homeDirectory}/.ssh/known_hosts ${./known_hosts}";
          ServerAliveInterval = 60;

          # Defaults from previous versions of the SSH module.
          ForwardAgent = false;
          AddKeysToAgent = "no";
          Compression = false;
          ServerAliveCountMax = 3;
          HashKnownHosts = false;
          ControlMaster = "no";
          ControlPath = "~/.ssh/master-%r@%n:%p";
          ControlPersist = "no";
        };
      };
    };
}

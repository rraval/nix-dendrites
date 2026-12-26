# nix-dendrites

Reusable NixOS and Home Manager modules for Linux and macOS hosts.

This repo exports modules, not machines. Each host has its own small flake that
pins nixpkgs, picks modules from here, and holds whatever is personal or specific
to that machine.

- `modules.homeManager.<module>`: user environment, for macOS, NixOS, or any other Linux
- `modules.nixos.<module>`: system configuration, NixOS only

# Patterns

- Every `.nix` file under `modules/` is loaded automatically.
- A module covers one topic. Several files can contribute to the same module, and a
  topic can have both a Home Manager and a NixOS half.
- Each module decides for itself what applies to which platform. Any Home Manager
  module is safe to import anywhere: parts that do not suit the platform do nothing.
- Modules do not define their own options. Identity, accounts, disks and secrets
  come from the host, through standard NixOS and Home Manager options.
- When a module needs something from the host and leaving it out would only fail
  later, it asserts, and the message says what to set.

To list the available modules, run this from a clone:

```sh
nix eval --json .#modules --apply 'builtins.mapAttrs (_: builtins.attrNames)'
```

# Adopting modules on a host

Replace the `<placeholders>` in these examples.

- `<dendrites-url>` is `git+file:///<absolute path to clone>` for a local clone, or
  `github:<owner>/<repo>` for a hosted one. Avoid `path:` for clones, it can fail on
  files inside `.git`.
- Follow a recent nixos-unstable. Older releases may lack options and packages.
- State versions are set once per host, to the release first installed. Do not
  change them on upgrades.

## Home Manager on any macOS or Linux host

Create `~/.config/home-manager/flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dendrites.url = "<dendrites-url>";
  };

  outputs =
    { nixpkgs, home-manager, dendrites, ... }:
    {
      homeConfigurations."<username>" = home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs {
          system = "<aarch64-darwin or x86_64-linux>";
          config.allowUnfree = true;
        };

        modules = (builtins.attrValues dendrites.modules.homeManager) ++ [
          {
            home.username = "<username>";
            home.homeDirectory = "<absolute path to home directory>";
            home.stateVersion = "<home-manager release>";
            programs.home-manager.enable = true;
            programs.git.settings.user = {
              name = "<full name>";
              email = "<email>";
            };
          }
        ];
      };
    };
}
```

Then:

- First time: `nix run home-manager/master -- switch --flake ~/.config/home-manager`
- After that: `just hm` from this repo, or `just update` to also update nixpkgs

On Linux distros other than NixOS, graphical programs may need extra OpenGL setup.
See the Home Manager manual on GPU support for non-NixOS systems.

## A whole NixOS host

Create `~/.config/nixos/flake.nix`, next to a `hardware-configuration.nix` from
`nixos-generate-config --show-hardware-config`:

```nix
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dendrites.url = "<dendrites-url>";
  };

  outputs =
    { nixpkgs, home-manager, dendrites, ... }:
    {
      nixosConfigurations."<hostname>" = nixpkgs.lib.nixosSystem {
        modules = (builtins.attrValues dendrites.modules.nixos) ++ [
          home-manager.nixosModules.home-manager
          ./hardware-configuration.nix
          ({ pkgs, ... }: {
            networking.hostName = "<hostname>";
            i18n.defaultLocale = "<locale>";
            time.timeZone = "<timezone>";
            system.stateVersion = "<nixos release>";

            users.users."<username>" = {
              isNormalUser = true;
              extraGroups = [ "wheel" ];
              shell = pkgs.fish;
              hashedPassword = "<output of mkpasswd>";
            };

            home-manager = {
              useUserPackages = true;
              useGlobalPkgs = true;
              users."<username>" = {
                imports = builtins.attrValues dendrites.modules.homeManager;
                home.stateVersion = "<home-manager release>";
                programs.git.settings.user = {
                  name = "<full name>";
                  email = "<email>";
                };
              };
            };
          })
        ];
      };
    };
}
```

- Set a real `hashedPassword` before switching. Accounts come only from this config,
  so a wrong hash locks you out.
- The hash is world readable in the Nix store and lands in git history, so keep the
  host flake private.
- Modules that grant access to hardware or services grant it to every normal user.
- For private flake inputs, put a GitHub token in `/etc/nix/extra-nix.conf`:
  `extra-access-tokens = github.com=<token>`

Then:

- `just nixos-build` to build without applying
- `just nixos` to apply

## Only some modules

`builtins.attrValues` opts a host into everything, including modules added here
later. To choose, use a list instead:

```nix
modules = [
  dendrites.modules.homeManager.<module>
  dendrites.modules.homeManager.<another module>
  ./home.nix
];
```

Or take everything except a few:

```nix
modules =
  builtins.attrValues (
    builtins.removeAttrs dendrites.modules.homeManager [ "<unwanted module>" ]
  )
  ++ [ ./home.nix ];
```

- The same works for `dendrites.modules.nixos`.
- A NixOS or nix-darwin config that already uses Home Manager can add modules to
  `home-manager.users.<username>.imports`.
- Some modules use programs that others install, so check the source when picking
  individually.

## Overriding a module

Settings merge with the host's own config. For anything that conflicts, use
`lib.mkForce`.

# Developing

- `just fmt` formats the code. `devbox` provides the tools.
- New files must be `git add`ed before a `git+file://` flake can see them.
- Changes reach a host after `nix flake update dendrites`, which `just hm` and
  `just nixos` run for you.
- If a module needs something only the host can provide, add an entry to `assertions`
  with a `message` that shows the exact option to set. Skip it when NixOS or Home
  Manager already checks, or when the module still works without it.

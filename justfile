_default:
    just --list

# Format code
fmt:
    devbox run treefmt

# Apply to current host assuming standalone Home Manager
hm:
    cd ~/.config/home-manager && nix flake update dendrites && home-manager switch

# Same as hm, but update all flakes
update:
    cd ~/.config/home-manager && nix flake update && home-manager switch

# Build this NixOS host without switching, using the flake in ~/.config/nixos
nixos-build *args="":
    cd ~/.config/nixos && nix flake update dendrites && nixos-rebuild build --flake . {{args}}

# Apply to this NixOS host, using the flake in ~/.config/nixos
nixos *args="":
    cd ~/.config/nixos && nix flake update dendrites && nixos-rebuild switch --sudo --flake . {{args}}

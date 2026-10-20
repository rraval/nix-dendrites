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

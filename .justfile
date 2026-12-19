host := "moyfii"
remote_dir := "~/homelab-check"

default:
    just --list

# Test-build the working tree on moyfii without switching (run from the Mac; no sudo)
check:
    git ls-files -co --exclude-standard -z | tar --null -T - -czf - | ssh {{host}} 'rm -rf {{remote_dir}} && mkdir -p {{remote_dir}} && tar -xzf - -C {{remote_dir}}'
    ssh {{host}} "cd {{remote_dir}} && nixos-rebuild build --flake '.#homelab' && rm -f result"

# Format .nix files with nixfmt (works on the Mac with Homebrew nixfmt)
fmt:
    git ls-files '*.nix' | grep -v '^hardware-configuration.nix$' | xargs nixfmt

# Lint .nix files with statix
lint:
    statix check . --ignore 'hardware-configuration.nix'

# [moyfii] Rebuild and switch from this checkout (git pull first!)
deploy:
    sudo nixos-rebuild switch --flake '.#homelab'

# [moyfii] Update flake.lock (needs Nix)
up:
    nix flake update

# [moyfii] Garbage collect old generations
gc:
    sudo nix-collect-garbage -d && nix-collect-garbage -d

# [moyfii] Verify and repair the nix store
repair:
    sudo nix-store --verify --check-contents --repair

# Edit an encrypted secret (defaults to the ProtonVPN config)
sops-edit file="secrets/protonvpn.conf":
    sops {{file}}

# Rotate the data key of every secret
sops-rotate:
    for file in secrets/*; do sops --rotate --in-place "$file"; done

# Re-encrypt every secret for the recipients in .sops.yaml
sops-update:
    for file in secrets/*; do sops updatekeys "$file"; done

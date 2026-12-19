# Homelab NixOS config

NixOS flake for the family server **moyfii** (NixOS 26.11; `system.stateVersion` stays `25.11`).
`main` is production: moyfii rebuilds from it every morning.

- Service inventory, ports, data paths and design rationale: `README.md`
- Runbooks (bootstrap, upgrades, secrets, ProtonVPN): `docs/`
- Area-specific gotchas load from `.claude/rules/` when you touch the matching files

## How changes reach moyfii

- The workstation is a Mac mini **without Nix**. Edit and commit there; build on moyfii.
- SSH with `ssh moyfii`. It works over the home LAN only (the alias and IP live in the user's
  `~/.ssh/config` and `CLAUDE.local.md`). Tailscale SSH policy blocks the Mac, so don't try the
  Tailscale hostname for SSH.
- Before pushing a `.nix` change, run `just check`. It copies the working tree to moyfii and runs
  `nixos-rebuild build`, which needs no sudo and doesn't touch the running system.
- **A push to `main` is a deploy.** `system.autoUpgrade` pulls `github:nmohsin/homelab#homelab`
  daily at 07:00 plus up to 1h (no reboot). Don't push half-finished work to `main`.
- Risky changes (major version bumps, data migrations, VPN): push to a side branch, have the user
  deploy from the commit ref, verify, then merge to `main`. Finish before 07:00.
- To deploy now, the user runs on moyfii:
  `sudo nixos-rebuild switch --refresh --flake 'github:nmohsin/homelab#homelab'`
- **Always single-quote flake refs.** The user's shell is zsh, which treats `#` as a glob and fails
  with "no matches found".
- Never deploy from a checkout on moyfii without `git pull` first. A stale checkout rolls the server back.
- You have no sudo on moyfii. Give the user the exact command and ask them to paste the output.

## Commands

| Command | Where | What |
|---|---|---|
| `just check` | Mac | Test-build the working tree on moyfii |
| `just fmt` / `just lint` | Mac or moyfii | nixfmt / statix |
| `just deploy` | moyfii | `nixos-rebuild switch` from the local checkout |
| `sudo nixos-rebuild switch --rollback` | moyfii | Roll back one generation |

Formatting is automatic: a Claude Code hook (`.claude/settings.json`) runs `nixfmt` on every `.nix`
file you edit and reports `statix` findings. Fix what statix reports.

## Hard rules

- Service ports are defined once in `specialArgs.ports` (`flake.nix`) and referenced as `ports.<name>`.
  The Tailscale hostname is `specialArgs.tailnetHost`; the time zone is `config.time.timeZone`. Don't
  retype either.
- Service ports open only on `networking.firewall.interfaces.tailscale0.allowedTCPPorts`, never globally.
- Containers use `virtualisation.oci-containers`. Never add `--restart` flags; systemd manages restarts.
- Pin new container images to version tags. Docker only pulls missing images, so `:latest` never
  updates. (Homepage, RaveBSD, Storyteller and qbit-port-sync are still on `:latest`.)
- Never hand-edit `hardware-configuration.nix`.
- Keep the LTS kernel (`pkgs.linuxPackages`); ZFS modules must match it.
- Native services without their own hardening use `hardened [ <writable paths> ]` from
  `lib/systemd.nix` (`NoNewPrivileges`, `PrivateTmp`, `ProtectHome`, `ProtectSystem = "strict"`).
  Modules that ship hardening (Nextcloud, Paperless, Immich) are left alone; Jellyfin and Bazarr only
  get small additions on top of theirs.
- Units that use `/data` start from `needsData` (`lib/systemd.nix`): after and requiring `zfs-mount.service`,
  so they never start against an unmounted pool.
- Create directories with `systemd.tmpfiles.rules`; keep activation scripts for copying or templating files.
- Secrets go through sops-nix, declared with `sops.secrets.<name>` in the module that uses them, never
  plain text in a module.
- System packages go in `modules/packages.nix`.
- `.justfile` is just syntax, not Make: write `$var`, not `$$var`.
- A change is done when the same commit updates `README.md` (port table, file structure) and, for a new
  service, `modules/homepage.nix`.

## Things configured outside Nix

These live in web UIs or were set by hand; don't expect to find them in the repo:
Uptime Kuma monitors, Grafana dashboards, Seerr/Immich/AudioBookshelf setup, arr remote path
mappings, the Mousehole MAM cookie, user passwords, and the ZFS properties
`com.sun:auto-snapshot=true` on `tank` and `=false` on `tank/downloads`.

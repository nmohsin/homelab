# Homelab

NixOS configuration for the family homelab server (hostname: `moyfii`).

## Working on this repo

`main` is production. moyfii rebuilds itself from `github:nmohsin/homelab#homelab` every day at 07:00 (plus up to an hour of random delay, no reboot), so **pushing to `main` deploys the next morning**.

The workstation is a Mac mini without Nix. Edit and commit on the Mac; builds run on moyfii.

**Mac setup (once):**

```bash
brew install sops age just nixfmt statix
mkdir -p ~/.config/sops/age
# Paste the age key from Bitwarden: only the comment lines and the AGE-SECRET-KEY-1... line, nothing else
chmod 600 ~/.config/sops/age/keys.txt
age-keygen -y ~/.config/sops/age/keys.txt   # should print the public key in .sops.yaml
```

`~/.ssh/config` needs a `moyfii` host pointing at moyfii's LAN address with user `nadeem`. SSH over Tailscale is blocked from the Mac (moyfii sits in a tailnet shared with ours, whose SSH policy doesn't admit it), so SSH only works from home.

**Making a change:**

1. Edit on the Mac. Claude Code formats `.nix` files automatically; otherwise run `just fmt` and `just lint`.
2. `just check` test-builds the working tree on moyfii without switching.
3. Push to `main` and wait for the morning run, or deploy right away on moyfii:
   ```bash
   sudo nixos-rebuild switch --refresh --flake 'github:nmohsin/homelab#homelab'
   ```
4. For risky changes, push to a branch and deploy that ref instead (`'github:nmohsin/homelab/<branch>#homelab'`), then merge once it works. See [docs/upgrades.md](docs/upgrades.md).

Always quote flake refs: zsh treats `#` as a glob and fails with `no matches found`.

## Hardware

- CPU: AMD (with ECC memory)
- Boot: 466GB NVMe (Kingston) — EFI, root, swap
- Storage: 4x 1.8TB WD Red SA500 SSDs — ZFS RAIDZ1 pool (`tank`), mounted at `/data`

## Architecture

### Network topology

```
┌─────────────────────────────────────────────────────────────┐
│  Tailscale Network (tailscale0)                             │
│                                                             │
│   Mac / Phone ──────────► moyfii.tail083295.ts.net          │
│                               │                             │
│   ┌─ Media ─────────────────────────────────────────────┐   │
│   │  Jellyfin :8096  Sonarr :8989  Radarr :7878         │   │
│   │  Readarr :8787   Prowlarr :9696  Bazarr :6767       │   │
│   │  Seerr :5055       AudioBookshelf :13378            │   │
│   │  RaveBSD :8888    Storyteller :8001                 │   │
│   └─────────────────────────────────────────────────────┘   │
│   ┌─ Downloads ─────────────────────────────────────────┐   │
│   │  FlareSolverr :8191                                 │   │
│   │  ┌─ Gluetun (ProtonVPN WireGuard) ──────────────┐   │   │
│   │  │  qBittorrent :8080   Mousehole :5010         │   │   │
│   │  └──────────────────────────────────────────────┘   │   │
│   └─────────────────────────────────────────────────────┘   │
│   ┌─ Documents ─────────────────────────────────────────┐   │
│   │  Paperless-ngx :28981    Nextcloud :8085            │   │
│   │  Stirling PDF  :8490     Immich :2283               │   │
│   └─────────────────────────────────────────────────────┘   │
│   ┌─ Monitoring ────────────────────────────────────────┐   │
│   │  Homepage :3000    Uptime Kuma :3001                │   │
│   │  Grafana :3030     Prometheus :9090                 │   │
│   └─────────────────────────────────────────────────────┘   │
│                                                             │
│   Local network can only reach SSH (port 22).               │
│   All service ports are bound to tailscale0 only.           │
│   qBittorrent traffic exits through Gluetun's VPN tunnel.   │
└─────────────────────────────────────────────────────────────┘
```

### Design decisions

- **Tailscale-only service access** — exposing services to the LAN would require firewall rules, port forwarding, and trusting every device on the network. Instead, all service ports are bound to `tailscale0` only, so they're reachable from any Tailnet device (Mac, phone, etc.) but completely invisible to the LAN. Tailscale handles authentication, so no additional auth layer is needed for internal services.
- **Media group (GID 994)** — Sonarr, Radarr, Bazarr, Jellyfin, and qBittorrent all need read/write access to the same directories under `/data`. A shared `media` group is the simplest way to express this without running any service as root or managing complex ACLs.
- **Docker via `virtualisation.oci-containers`** — running `docker-compose` separately would mean managing a parallel lifecycle outside NixOS. Using `virtualisation.oci-containers` instead keeps containers part of the declarative system config: NixOS generates a systemd unit per container, handling restarts and dependencies consistently with native services. Do not use Docker's `--restart` flags (they conflict with systemd).
- **Centralized port numbers** — with many services, port assignments scattered across modules are easy to collide and hard to audit. Defining all ports once in `flake.nix` as `specialArgs.ports` gives a single place to check what's in use and change a port without hunting through multiple files.
- **Native vs Docker** — native NixOS modules (Jellyfin, Seerr, Sonarr, Radarr, Readarr, Prowlarr, Bazarr, Paperless-ngx, Nextcloud, Immich, Stirling PDF, AudioBookshelf, Prometheus, Grafana) are preferred because NixOS manages their users, systemd hardening, and config files properly. Docker is used only where no native module exists or where the container approach is materially simpler (Gluetun, qBittorrent, qbit-port-sync, Mousehole, FlareSolverr, Recyclarr, Homepage, Uptime Kuma, cAdvisor, RaveBSD, Storyteller).
- **Recyclarr** — keeping Sonarr and Radarr quality profiles aligned with the TRaSH Guide manually would be a recurring chore prone to drift. Recyclarr automates this by syncing quality profiles and custom formats every 6 hours. Config is inline in `arr.nix`; API keys are in `secrets/arr-api-keys.yaml` (sops-encrypted).
- **qBittorrent through Gluetun** — routing torrent traffic through a VPN prevents the ISP from seeing it, avoiding throttling and DMCA notices. qBittorrent uses `--network=container:gluetun` so all its traffic exits through Gluetun's ProtonVPN WireGuard tunnel; it cannot accidentally bypass the VPN. The WebUI port (8080) is exposed through Gluetun's port mappings.
- **qbit-port-sync sidecar** — ProtonVPN's port-forwarded port changes on every VPN reconnect, and a stale port silently breaks incoming peer connections (seeding stalls, swarm health degrades). The `qbit-port-sync` sidecar (event-driven, Go, shares Gluetun's netns) watches Gluetun's `forwarded_port` file and updates qBittorrent's listening port via the Web API in under a second — no manual UI edits, no polling.
- **Secrets via sops-nix** — secrets need to live somewhere, and keeping them outside the repo means manual copying to the server on every change. sops-nix allows secrets to be encrypted with age keys and committed to the repo safely. At boot, sops-nix decrypts them using the machine's SSH host key — no manual steps needed after a rebuild.
- **ZFS snapshot policy** — daily (7), weekly (4), monthly (3). Frequent (15-min) and hourly snapshots are disabled because the media workload is write-once: files are large, rarely modified after import, and not worth the storage cost of high-frequency snapshots. `/data/downloads` is excluded, so deleted torrents free their space right away. See [Backups and snapshots](#backups-and-snapshots).
- **Gluetun starts after Tailscale** — if the WireGuard tunnel comes up first, it can claim routes that Tailscale needs, preventing Tailscale from connecting at boot. Ordering Gluetun after `tailscaled` avoids this conflict.
- **Prometheus + Grafana over Uptime Kuma alone** — Uptime Kuma only gives binary up/down status. Prometheus adds time-series metrics (CPU, RAM, disk fill rate, arr queue depths, container resource usage) that let you spot trends before they become outages. Both run as native NixOS services. Exportarr provides per-service arr metrics without modifying the arr services themselves; cAdvisor covers Docker containers.

### Port reference

| Service | Port | Type | Module | Notes |
|---|---|---|---|---|
| AudioBookshelf | 13378 | Native NixOS | `audiobookshelf.nix` | Pinned to 3.0.1 via `nixpkgs-audiobookshelf`; libraries configured in web UI |
| Bazarr | 6767 | Native NixOS | `arr.nix` |  |
| FlareSolverr | 8191 | Docker | `arr.nix` |  |
| Grafana | 3030 | Native NixOS | `monitoring.nix` | Dashboards imported in web UI |
| Homepage | 3000 | Docker | `homepage.nix` | Config regenerated on every rebuild |
| Immich | 2283 | Native NixOS | `immich.nix` | `/data/immich` (dataset `tank/immich`), PostgreSQL + Redis |
| Jellyfin | 8096 | Native NixOS | `jellyfin.nix` |  |
| Seerr (formerly Jellyseerr) | 5055 | Native NixOS | `jellyfin.nix` | `services.seerr` |
| Mousehole | 5010 | Docker/Gluetun | `downloads.nix` | MAM cookie pasted in web UI |
| Nextcloud | 8085 | Native NixOS | `nextcloud.nix` | `/data/nextcloud`, PostgreSQL + Redis, Nextcloud 35 |
| Paperless-ngx | 28981 | Native NixOS | `paperless.nix` | `/data/paperless`, SQLite |
| Prometheus | 9090 | Native NixOS | `monitoring.nix` |  |
| Prowlarr | 9696 | Native NixOS | `arr.nix` |  |
| qBittorrent | 8080 | Docker/Gluetun | `downloads.nix` | Downloads to `/data/downloads` |
| Radarr | 7878 | Native NixOS | `arr.nix` |  |
| RaveBSD | 8888 | Docker | `ravebsd.nix` | Shelves into `/data/media/books`, `/audiobooks` |
| Readarr | 8787 | Native NixOS | `arr.nix` |  |
| Sonarr | 8989 | Native NixOS | `arr.nix` | Pinned to 4.x via `nixpkgs-sonarr4` |
| Stirling PDF | 8490 | Native NixOS | `stirling-pdf.nix` |  |
| Storyteller | 8001 | Docker | `storyteller.nix` | `/var/lib/storyteller` |
| Uptime Kuma | 3001 | Docker | `monitoring.nix` | Monitors configured in web UI |

Port numbers are defined in `flake.nix` as `specialArgs.ports`, next to `specialArgs.tailnetHost` (the Tailscale hostname). Internal-only scrape targets (node_exporter :9100, exportarr :9707-9711, cAdvisor :9800) are not listed — they are localhost-only and have no firewall rules.

## File structure

```
flake.nix                   # Entry point: pins nixpkgs 26.11, nixpkgs-sonarr4 (Sonarr 4.x), nixpkgs-audiobookshelf (AudioBookshelf 3.0.1), sops-nix; defines specialArgs (ports, tailnetHost, containerUid)
flake.lock                  # Locked dependency versions (auto-generated by nix flake update)
configuration.nix           # Top-level config: boot, locale, nix GC, imports all modules (grouped by purpose)
hardware-configuration.nix  # Machine-generated by nixos-generate-config — do not hand-edit
.sops.yaml                  # SOPS encryption rules: age key recipients (Mac + host SSH key)
.justfile                   # Task runner: check, deploy, fmt, lint, gc, sops commands (run 'just' to list)
CLAUDE.md                   # Instructions for Claude Code (workflow, hard rules)
.claude/
  settings.json             # Claude Code permissions + hook that formats edited .nix files
  hooks/format-nix.sh       # nixfmt + statix on each edited .nix file
  rules/                    # Gotchas that load only when matching files are edited (vpn, zfs, services, monitoring)
  skills/                   # nix-add-service (new-service checklist), nix-debug (read-only diagnostics over SSH)
secrets/
  protonvpn.conf            # Encrypted ProtonVPN WireGuard config (sops-encrypted, binary format)
  arr-api-keys.yaml         # Encrypted Sonarr/Radarr/Prowlarr/Bazarr/Readarr API keys for Recyclarr and exportarr (sops-encrypted, yaml format)
  storyteller.yaml          # Encrypted Storyteller secret key
lib/
  systemd.nix               # hardened (standard sandboxing) and needsData (wait for the ZFS mounts) helpers
docs/
  protonvpn.md              # Runbook: updating the ProtonVPN WireGuard config
  adding-a-secret.md        # Runbook: adding a new sops-encrypted secret
  bootstrap.md              # Runbook: fresh NixOS install from scratch
  upgrades.md               # Runbook: risky upgrades (NixOS releases, major app versions)
modules/
  users.nix                 # User accounts (nadeem, fiifii), media group (GID 994)
  ssh.nix                   # OpenSSH: key-only auth, no root login, no interactive auth
  packages.nix              # System packages (cli tools, Ghostty terminfo, etc.), zsh + oh-my-zsh config
  networking.nix            # Hostname (moyfii), firewall base (SSH on all interfaces)
  zfs.nix                   # ZFS pool "tank", auto-snapshots, ZED health alerts to ntfy.sh
  tailscale.nix             # Tailscale VPN client (opens UDP 41641), Tailscale SSH
  secrets.nix               # sops-nix: decrypt with the SSH host key (each secret is declared in the module that uses it)
  docker.nix                # Docker engine and the oci-containers backend used by every container
  downloads.nix             # Docker: Gluetun (ProtonVPN WireGuard) + qBittorrent (uses Gluetun network) + qbit-port-sync (syncs forwarded port into qBittorrent) + Mousehole (updates MAM dynamic seedbox IP); ProtonVPN secret
  jellyfin.nix              # Jellyfin + Seerr (native NixOS)
  arr.nix                   # Sonarr, Radarr, Readarr, Prowlarr, Bazarr (native NixOS), FlareSolverr + Recyclarr (Docker), arr API key secrets
  homepage.nix              # Homepage dashboard (Docker); tiles generated from a Nix list, written by an activation script
  paperless.nix             # Paperless-ngx (native NixOS) — document management with OCR
  nextcloud.nix             # Nextcloud 35 (native NixOS) — file sync with PostgreSQL + Redis
  immich.nix                # Immich (native NixOS) — photo/video backup on the tank/immich dataset
  stirling-pdf.nix          # Stirling PDF (native NixOS) — local PDF tools (merge, split, convert, OCR)
  audiobookshelf.nix        # AudioBookshelf (native NixOS) — audiobook and podcast server, reads /data/media
  monitoring.nix            # Prometheus + Grafana (native NixOS), node_exporter, exportarr x5, cAdvisor (Docker), Uptime Kuma (Docker)
  ravebsd.nix               # RaveBSD book/audiobook search (Docker)
  files/seccomp-chromium.json # seccomp profile for RaveBSD's headless Chromium
  storyteller.nix           # Storyteller narrated ebook sync (Docker), secret key in secrets/storyteller.yaml
  auto-update.nix           # Daily auto-upgrade from GitHub flake (no auto-reboot)
```

## Procedures

### Applying changes

See [Working on this repo](#working-on-this-repo). To deploy from a checkout on moyfii instead of GitHub, `git pull` first: deploying a stale checkout rolls the server back to whatever it contains.

```bash
cd ~/homelab && git pull && just deploy
```

### Common operations

All common operations are in `.justfile`. Run `just` to list them:

| Command | What it does |
|---------|-------------|
| `just check` | (Mac) Test-build the working tree on moyfii, without switching |
| `just fmt` | Format all .nix files (nixfmt) |
| `just lint` | Lint all .nix files (statix) |
| `just deploy` | (moyfii) Rebuild and switch from the local checkout |
| `just up` | (moyfii) Update flake.lock |
| `just gc` | (moyfii) Garbage collect old generations |
| `just repair` | (moyfii) Verify and repair the nix store |
| `just sops-edit [file]` | Edit an encrypted secret (default: ProtonVPN config) |
| `just sops-rotate` | Rotate all secret encryption keys |
| `just sops-update` | Update encryption keys in all secrets |

### Rollback

```bash
sudo nixos-rebuild switch --rollback
```

### ZFS commands

```bash
zpool status          # Pool health
zpool list            # Capacity overview
zfs list              # Datasets and usage
zfs list -t snapshot  # List all snapshots
```

### SSH access

- **From the Mac**: `ssh moyfii`, an alias in `~/.ssh/config` for moyfii's LAN address. Home network only.
- **Over Tailscale**: blocked from the Mac. moyfii is in a tailnet shared with ours, and that tailnet's Tailscale SSH policy doesn't admit the Mac. Web services over Tailscale work normally.
- Terminal: moyfii has Ghostty's terminfo installed, so SSH from Ghostty works without `TERM` overrides.

After first rebuild with Tailscale, authenticate once: `sudo tailscale up --ssh`

### Updating nixpkgs

Run `nix flake update` on moyfii (the Mac has no Nix), test with `nixos-rebuild build`, then commit `flake.lock` and push. If the new system misbehaves after a switch, roll back with `sudo nixos-rebuild switch --rollback` and revert the `flake.lock` commit, or the next morning's auto-upgrade will reapply it. Kernel changes need a reboot. For a new NixOS release or a major app version, follow [docs/upgrades.md](docs/upgrades.md).

### Backups and snapshots

- **ZFS auto-snapshots** — configured in `modules/zfs.nix`, but they only cover datasets with the `com.sun:auto-snapshot` property. It is set by hand, not in Nix:
  ```bash
  sudo zfs set com.sun:auto-snapshot=true tank
  sudo zfs set com.sun:auto-snapshot=false tank/downloads
  zfs get -r com.sun:auto-snapshot tank   # check
  ```
- **Manual backups** — `/data/backups` holds pre-upgrade copies (e.g. the pre-26.11 `/var/lib` tarball and Nextcloud `pg_dump` files). Delete them a couple of weeks after an upgrade proves stable.
- **Immich** — writes nightly database dumps to `/data/immich/backups`. Restoring needs both a dump and the photo files.
- **Gap: no off-site copy.** Everything, snapshots included, lives on the one pool. Keep phone and iCloud copies of photos until an off-site backup exists.

### Monitoring

**Uptime Kuma** — `http://moyfii.tail083295.ts.net:3001`. Monitors configured in the web UI (not Nix). Data persists in `/var/lib/uptime-kuma`. Monitor URLs use the Tailscale FQDN; Sonarr, Radarr, and Prowlarr should use the `/ping` endpoint (root URL returns non-200).

**Prometheus** — `http://moyfii.tail083295.ts.net:9090`. Scrapes node_exporter (system metrics + ZFS), exportarr instances (Sonarr/Radarr/Readarr/Prowlarr/Bazarr queue metrics), and cAdvisor (Docker container metrics) every 1 minute.

**Grafana** — `http://moyfii.tail083295.ts.net:3030`. Prometheus datasource is provisioned automatically from Nix config. Dashboards are imported manually via the UI. Recommended community dashboard IDs: Node Exporter Full (1860), cAdvisor (14282), exportarr-Sonarr (12530). Admin password is set on first login.

**ZFS health (ZED)** — pool events are sent to [ntfy.sh](https://ntfy.sh) topic `homelab-moyfii-zfs`. Subscribe from any device:

```bash
# Terminal
curl -s https://ntfy.sh/homelab-moyfii-zfs/json

# Phone: install ntfy app, subscribe to homelab-moyfii-zfs
```

**Note:** this topic is public — anyone who knows the name can subscribe. To change it, edit `ntfyTopic` in `modules/zfs.nix` and rebuild.

### Homepage dashboard

Available at `http://moyfii:3000` (or `http://moyfii.tail083295.ts.net:3000`) from any Tailnet device.

Config is managed in `modules/homepage.nix` — the activation script writes config files to `/var/lib/homepage/` on every rebuild. Edits made through the Homepage UI will not persist across rebuilds.

### Secrets management

Secrets are encrypted with [sops-nix](https://github.com/Mic92/sops-nix) using age encryption. Two keys are configured in `.sops.yaml`:

- **Personal age key** — for encrypting/editing secrets on your Mac. Lives at `~/.config/sops/age/keys.txt` (backed up in Bitwarden).
- **Homelab SSH host key** — for decrypting secrets at boot on the server. Derived automatically from `/etc/ssh/ssh_host_ed25519_key`.

No manual steps are needed on the server after a rebuild — sops-nix handles decryption automatically.

## Runbooks

Step-by-step guides for common tasks live in `docs/`:

- [Bootstrap (fresh NixOS install)](docs/bootstrap.md)
- [Upgrades (NixOS releases, major app versions)](docs/upgrades.md)
- [Updating the ProtonVPN config](docs/protonvpn.md)
- [Adding a new encrypted secret](docs/adding-a-secret.md)

To add a service, ask Claude Code (it follows the `nix-add-service` skill) or follow the same checklist by hand in `.claude/skills/nix-add-service/SKILL.md`.

## External dependencies

| Dependency | Purpose | Where configured |
|-----------|---------|-----------------|
| Tailscale account | VPN overlay for all service access | `modules/tailscale.nix`; one-time `tailscale up --ssh` |
| ProtonVPN account | WireGuard config for torrent VPN | `secrets/protonvpn.conf` (encrypted) |
| SOPS age key | Encrypt/decrypt secrets on Mac | `~/.config/sops/age/keys.txt`; backup in Bitwarden |
| ntfy.sh | ZFS health alerts | `modules/zfs.nix` (public topic — consider changing) |

## Users and permissions

- `nadeem`: wheel, docker, networkmanager, SSH key auth
- `fiifii`: wheel, networkmanager, password auth
- Passwords are set with `passwd`, not in Nix
- `media` group (GID 994): sonarr, radarr, readarr, bazarr, jellyfin, and the qBittorrent container (PGID=994)
- `/data/downloads` and `/data/media/{tv,movies,books,audiobooks}`: owned `root:media`, mode 775, setgid

## Known issues

- Grafana's `secret_key` is in plain text in `modules/monitoring.nix`, in a public repo. Low risk behind Tailscale; moving it to sops means re-entering any credentials Grafana stores.
- Readarr can't use qBittorrent 5.x as a download client (upstream unmaintained). Search and library management work.
- AudioBookshelf has no `/metrics` endpoint (advplyr/audiobookshelf#3831); it is monitored by Uptime Kuma only.
- Recyclarr 9 and Sonarr 5 are deliberately not adopted yet (config rewrite needed; Sonarr 5 is a prerelease).
- Homepage, RaveBSD, Storyteller and qbit-port-sync images are on `:latest`, which never refreshes once pulled.

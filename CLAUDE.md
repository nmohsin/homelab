# Homelab NixOS Config

## Identity

- Hostname: moyfii
- NixOS 26.11, flakes enabled (`system.stateVersion` stays 25.11)
- Remote: git@github.com:nmohsin/homelab.git
- Rebuild: `just deploy` (or `sudo nixos-rebuild switch --flake '.#homelab'`)

## Architecture

- Config is modular: one file per concern in `modules/`
- All service ports open only on `tailscale0` — unreachable from LAN, only via Tailnet
- Port numbers defined as `specialArgs.ports` in `flake.nix`, passed to modules
- Docker managed via `virtualisation.oci-containers` (systemd lifecycle, not docker-compose)
- Secrets via sops-nix — encrypted with age, decrypted at boot using SSH host key
- Formatter: nixfmt-tree (defined in flake.nix). Linter: statix. Both run automatically via pre-commit hook — do not run manually
- Native services have systemd hardening (ProtectSystem=strict, NoNewPrivileges, PrivateTmp, ProtectHome). Some NixOS modules (e.g. Paperless, Nextcloud) ship their own hardening — don't duplicate it or overrides will conflict

## Services

- **Native NixOS**: Sonarr, Radarr, Readarr, Prowlarr, Bazarr, Jellyfin, Jellyseerr (all in `arr.nix`), Paperless-ngx (`paperless.nix`), Nextcloud (`nextcloud.nix`), Immich (`immich.nix`), Stirling PDF (`stirling-pdf.nix`), AudioBookshelf (`audiobookshelf.nix`), Prometheus + Grafana (`monitoring.nix`)
- **Docker**: qBittorrent (`vpn.nix`), Gluetun (`vpn.nix`), qbit-port-sync (`vpn.nix`), Mousehole (`vpn.nix`), FlareSolverr (`arr.nix`), Recyclarr (`arr.nix`), Homepage (`homepage.nix`), Uptime Kuma (`monitoring.nix`), cAdvisor (`monitoring.nix`)
- qBittorrent uses `--network=container:gluetun` — all traffic routes through ProtonVPN
- qbit-port-sync watches `/var/lib/gluetun/forwarded_port` (bind-mounted from Gluetun) and pushes the current forwarded port into qBittorrent's Web API. Shares gluetun's netns so it reaches qBittorrent as localhost — relies on qBittorrent's "Bypass authentication for clients on localhost" (default-on in LSIO qBittorrent). If disabled, add `QBIT_USER`/`QBIT_PASS` env vars sourced from sops
- Mousehole (`tmmrtn/mousehole`) keeps MyAnonaMouse's dynamic seedbox IP aligned with Gluetun's current VPN egress IP by periodically calling `t.myanonamouse.net/json/dynamicSeedbox.php`. Web UI on port 5010, exposed through Gluetun's port mapping. Shares gluetun's netns so MAM sees the same source IP as qBittorrent's traffic
- Homepage config written by NixOS activation script from `homepage.nix` — UI edits do not persist
- All service links in Homepage use Tailscale FQDN: `http://moyfii.tail083295.ts.net:PORT`
- Recyclarr syncs TRaSH Guide quality profiles/custom formats into Sonarr+Radarr every 6h — config in `arr.nix`, API keys in `secrets/arr-api-keys.yaml`
- Paperless-ngx provides document management with OCR, full-text search, auto-classification — data at `/data/paperless` on ZFS, PostgreSQL backend
- Nextcloud provides file sync, sharing, and collaboration — data at `/data/nextcloud` on ZFS, PostgreSQL + Redis backend, nginx on port 8085
- Immich provides photo and video backup with face recognition and search (CPU only) — files at `/data/immich` (ZFS dataset `tank/immich`), PostgreSQL + Redis backend
- Storyteller (`storyteller.nix`) syncs narrated ebooks (text + audio alignment) — data at `/var/lib/storyteller`, secret key in `secrets/storyteller.yaml` (sops). Must create the secret before first deploy: `sops secrets/storyteller.yaml`, add `storyteller_secret_key: <openssl rand -base64 32 output>`
- RaveBSD (`ravebsd.nix`) provides self-hosted book/audiobook search across LibGen, Anna's Archive, Z-Library, etc. — downloads directly to server and shelves into `/data/media/books` and `/data/media/audiobooks`. qBittorrent integration configured in RaveBSD's admin panel after first deploy (URL: `http://localhost:8080`, bypass-auth works since it shares the host network). Z-Lib/Mobilism credentials set in admin panel under Libraries. seccomp profile stored at `modules/files/seccomp-chromium.json`
- Prometheus scrapes node_exporter (system + ZFS), exportarr instances (arr queue metrics for Sonarr/Radarr/Readarr/Prowlarr/Bazarr), and cAdvisor (Docker) — all exporter ports are localhost-only, no firewall rules needed
- Grafana datasource is provisioned from Nix; dashboards are imported manually via the UI
- arr API keys in `secrets/arr-api-keys.yaml` are shared between Recyclarr and exportarr — secrets use `mode = "0444"` so exportarr's DynamicUser services can read them
- Daily auto-upgrade from GitHub flake (07:00 ± 1h, no auto-reboot) — see `auto-update.nix`

## Users and permissions

- nadeem: wheel, docker, networkmanager, SSH key auth
- fiifii: wheel, networkmanager, password auth
- media group GID 994: sonarr, radarr, readarr, bazarr, jellyfin users + qBittorrent container (PGID=994)
- `/data/downloads`, `/data/media/tv`, `/data/media/movies`, `/data/media/books`, `/data/media/audiobooks`: owned `root:media`, mode 775, setgid

## Conventions

- Common operations are in `.justfile` — run `just` to list them
- One module per concern in `modules/`
- `hardware-configuration.nix` is machine-generated — never hand-edit
- System packages go in `modules/packages.nix`
- New service ports: add to `specialArgs.ports` in `flake.nix`, reference as `ports.<name>` in module
- New firewall openings: add to `networking.firewall.interfaces.tailscale0.allowedTCPPorts` in the relevant module
- Keep CLAUDE.md and README.md updated when system changes are made

## Gotchas: ZFS

- LTS kernel required (`pkgs.linuxPackages`, not `pkgs.linuxPackages_latest`) — ZFS modules must match running kernel
- Changing kernel packages requires a reboot (module mismatch otherwise)
- `boot.zfs.extraPools` fails harmlessly on rebuild if the pool doesn't exist yet
- `networking.hostId` in `modules/zfs.nix` is machine-specific — must match `head -c 8 /etc/machine-id`
- ZFS auto-snapshots: 7 daily, 4 weekly, 3 monthly (frequent/hourly disabled — media workload)

## Gotchas: VPN / ProtonVPN

- ProtonVPN WireGuard conf requires manual edits: (1) remove DNS line, (2) remove IPv6 from Address, (3) uncomment IPv6 endpoint
- `AllowedIPs` must exclude `100.64.0.0/10` (Tailscale CGNAT range) — including it breaks Tailscale
- Gluetun/WireGuard configured to start after `tailscaled` to avoid boot ordering conflicts
- On fresh setup, pull qBittorrent image before Gluetun starts — pulls fail through the VPN: `sudo systemctl stop docker-gluetun && sudo docker pull lscr.io/linuxserver/qbittorrent:5.3.1 && sudo systemctl start docker-gluetun`
- Do not set qBittorrent's listening port manually in the Web UI — qbit-port-sync will overwrite it whenever Gluetun's forwarded port changes. Same reason: don't add UPnP-based port setters, they'll fight the sidecar
- Gluetun's `VPN_PORT_FORWARDING_STATUS_FILE` must point inside `/tmp/gluetun/` (the shared mount), otherwise qbit-port-sync can't see updates

## Gotchas: Docker / Containers

- Never use `--restart=unless-stopped` with `virtualisation.oci-containers` — NixOS manages restarts via systemd; combining both prevents containers from starting
- ArrStack container images are pinned to version tags (`vpn.nix`, `arr.nix`) except qbit-port-sync — Docker only pulls missing images, so bump the tag to update; `:latest` never refreshes
- Recyclarr bind-mounts the host's `/etc/resolv.conf` — Docker's generated one can't resolve github.com, which makes every sync fail
- qBittorrent downloads to `/downloads` inside container = `/data/downloads` on host

## Gotchas: Services

- Sonarr, Radarr, and Readarr need remote path mappings in their web UIs: host `localhost`, remote `/downloads`, local `/data/downloads`
- Readarr's qBittorrent download client integration is broken against qBittorrent 5.x — Readarr rejects the new 204-empty-body auth response and won't be fixed upstream (project unmaintained). Search/metadata/library management still work
- Jellyseerr integrations (Sonarr, Radarr, Jellyfin) are configured in its web UI after first deploy — no Nix config for API keys
- Don't set `services.jellyseerr.configDir` — NixOS bug #457739 breaks startup if changed from default
- Expect `services.jellyseerr` → `services.seerr` module rename in a future nixpkgs update (PR #500782)
- Homepage config at `/var/lib/homepage/` is overwritten on every rebuild — edit `modules/homepage.nix`, not the container filesystem
- Nextcloud's NixOS module owns the nginx config — adding another nginx-backed service requires coordinating virtual hosts
- Paperless uses SQLite (`/data/paperless/data/db.sqlite3`) — v3 obeys `PAPERLESS_DBENGINE`, so don't set it without migrating the data
- Sonarr is pinned to 4.x via the `nixpkgs-sonarr4` input because 26.11 ships a v5 prerelease; `nix flake update` won't move it
- Nextcloud admin user is not managed by Nix; change its password via web UI or `nextcloud-occ user:resetpassword admin`
- Nextcloud upgrades are version-locked (`pkgs.nextcloud35`) — can't skip major versions, bump explicitly
- Immich needs the `tank/immich` dataset before first deploy (`sudo zfs create tank/immich`) — `immich-server` refuses to start unless `/data/immich` is a mount point
- Immich accounts, storage template and storage labels are set in its web UI, not Nix. The first account created becomes the admin
- Immich writes nightly database dumps to `/data/immich/backups`; restoring needs both a dump and the photo files
- AudioBookshelf reads/writes `/data/media` (ReadWritePaths) and `/var/lib/audiobookshelf`; libraries are configured in the AB web UI, not Nix — state persists in `/var/lib/audiobookshelf`
- AudioBookshelf has no `/metrics` endpoint (upstream issue advplyr/audiobookshelf#3831) — monitor via Uptime Kuma only, not Prometheus
- Mousehole state (MAM cookie) lives in `/var/lib/mousehole` — not managed by Nix. Paste the `mam_id` cookie once via the web UI after first deploy
- MAM session must be created with "Allow session to set dynamic seedbox IP" enabled (Preferences → Security on myanonamouse.net) before Mousehole can update anything
- MAM also ASN-locks sessions — sticking with ProtonVPN keeps the ASN stable; switching VPN providers requires creating a new MAM session
- On fresh setup, pull `tmmrtn/mousehole` before Gluetun starts (same VPN-blocks-pulls issue as qBittorrent): `sudo systemctl stop docker-gluetun && sudo docker pull tmmrtn/mousehole:0.6.0 && sudo systemctl start docker-gluetun`

## Gotchas: Users / Auth

- User passwords are set imperatively with `passwd`, not in nix config
- Tailscale requires one-time `sudo tailscale up --ssh` after first rebuild

## Gotchas: Monitoring

- Uptime Kuma uses `--network=host` so it can reach all local services — monitor URLs use the Tailscale FQDN
- Uptime Kuma monitors are configured in its web UI, not in Nix — data persists in `/var/lib/uptime-kuma`
- Sonarr/Radarr/Prowlarr monitors should use the `/ping` endpoint (root URL returns non-200)
- ZED alerts go to ntfy.sh topic `homelab-moyfii-zfs` — this topic is public; change in `modules/zfs.nix` or self-host ntfy for privacy
- exportarr exporters use `DynamicUser = true` — no static NixOS user is created, so sops secrets cannot use `owner = "exportarr-*"` (that key won't exist in `config.users.users`); use `mode = "0444"` instead
- Grafana datasource must have `jsonData.timeInterval = "60s"` — without it, `$__rate_interval` is underestimated for short time ranges (<1h) and panels show "No data"
- Prometheus and Grafana (ports 9090, 3030) are open on `tailscale0`; exporter ports (9100, 9707-9710, 9800) are localhost-only and need no firewall rules

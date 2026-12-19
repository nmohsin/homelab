---
paths:
  - "modules/arr.nix"
  - "modules/jellyfin.nix"
  - "modules/nextcloud.nix"
  - "modules/paperless.nix"
  - "modules/immich.nix"
  - "modules/audiobookshelf.nix"
  - "modules/storyteller.nix"
  - "modules/ravebsd.nix"
  - "modules/stirling-pdf.nix"
  - "modules/homepage.nix"
---

# Service gotchas

## Arr stack

- Sonarr is pinned to 4.x via the `nixpkgs-sonarr4` input (26.11 ships a v5 prerelease);
  `nix flake update` won't move it.
- Sonarr, Radarr and Readarr need remote path mappings in their UIs: host `localhost`, remote
  `/downloads`, local `/data/downloads`.
- Readarr can't use qBittorrent 5.x as a download client (rejects the 204 auth response; Readarr is
  unmaintained). Search and library management still work.
- Seerr (formerly Jellyseerr) is `services.seerr` in `jellyfin.nix`; its state dir is still
  `/var/lib/jellyseerr`. Its integrations are configured in its web UI.
- Recyclarr syncs TRaSH profiles into Sonarr and Radarr every 6h and overwrites manual edits to the
  synced profiles. It bind-mounts the host `/etc/resolv.conf`; Docker's generated one can't resolve
  github.com.
- arr API keys in `secrets/arr-api-keys.yaml` are shared by Recyclarr and exportarr.

## Nextcloud

- Version-locked (`pkgs.nextcloud35`). Upgrade one major version at a time, never skip.
- The module owns the nginx config; another nginx-backed service needs coordinated virtual hosts.
- The admin user isn't managed by Nix (`nextcloud-occ user:resetpassword admin`).
- After a glibc bump PostgreSQL may warn about a collation version mismatch. Fix with `REINDEX` and
  `ALTER DATABASE ... REFRESH COLLATION VERSION` (see `docs/upgrades.md`).

## Paperless

- Uses SQLite (`/data/paperless/data/db.sqlite3`). v3 obeys `PAPERLESS_DBENGINE`; don't set it
  without migrating the data.

## Immich

- Files live on the `tank/immich` dataset at `/data/immich`; `immich-server` refuses to start unless
  it is a mount point. Shares PostgreSQL with Nextcloud, so an Immich deploy can restart PostgreSQL.
- Accounts, storage template and storage labels are set in its web UI. Nightly DB dumps go to
  `/data/immich/backups`.

## Others

- AudioBookshelf libraries are configured in its web UI (state in `/var/lib/audiobookshelf`). It has
  no `/metrics` endpoint, so monitor it with Uptime Kuma only.
- Storyteller needs `storyteller_secret_key` in `secrets/storyteller.yaml` before first deploy.
- RaveBSD's qBittorrent and library credentials are set in its admin panel; its seccomp profile is
  `modules/files/seccomp-chromium.json`.
- Homepage config is written to `/var/lib/homepage/` on every rebuild from `modules/homepage.nix`;
  UI edits don't persist. Tiles are built with `tile "Name" "icon" ports.x "Description"` and
  written out with `builtins.toJSON` (JSON is valid YAML).

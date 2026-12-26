# Upgrades (NixOS releases, major app versions)

Use this for anything that migrates data or can't be rolled back cleanly: a new NixOS release, Jellyfin/Paperless/Nextcloud/Immich major versions, Gluetun changes. Routine updates can go straight to `main`.

The constraint: moyfii auto-upgrades from `main` at 07:00 (plus up to 1h). Never leave `main` in a state you haven't deployed and checked, and finish before 07:00.

## Steps

1. **Plan and test-build.** Make the change on a branch and run `just check` (builds on moyfii, switches nothing). Read the NixOS release notes for anything you run.
2. **Push the branch, not `main`.**
3. **Back up**, on moyfii. Stop services whose data will migrate so the copies are consistent:
   ```bash
   sudo zfs snapshot -r tank@pre-<change>
   sudo install -d -m 700 /data/backups
   # Nextcloud (or any PostgreSQL database):
   sudo sh -c 'umask 077; sudo -u postgres pg_dump -Fc nextcloud > /data/backups/nextcloud-pre-<change>.dump'
   ```
   For a NixOS release, also tar `/var/lib` (excluding `docker`) to `/data/backups`, since it lives on the root disk outside the pool.
4. **Deploy the exact commit**, quoted:
   ```bash
   sudo nixos-rebuild switch --flake 'github:nmohsin/homelab/<commit>#homelab'
   ```
   Use `boot` instead of `switch` and reboot for kernel or release upgrades.
5. **Verify** the affected services (log in, open a file, check `systemctl --failed`).
6. **Merge to `main`** only once it works. Keep the backups for a couple of weeks.

## Gotchas

- **Nextcloud** can't skip major versions. Go one at a time (e.g. 33 → 34 → 35), deploying and checking each, and bump `services.nextcloud.package` explicitly. Check `sudo nextcloud-occ app:list --shipped=false` first for apps that may lack support.
- **PostgreSQL collation mismatch** after a glibc bump (warning: "database ... has a collation version mismatch"). With the database's users stopped and a dump taken:
  ```bash
  sudo -u postgres psql -d nextcloud -v ON_ERROR_STOP=1 \
    -c 'REINDEX DATABASE nextcloud' \
    -c 'ALTER DATABASE nextcloud REFRESH COLLATION VERSION' \
    -c 'ALTER DATABASE template1 REFRESH COLLATION VERSION' \
    -c 'ALTER DATABASE postgres REFRESH COLLATION VERSION'
  ```
  Repeat the first two lines for other databases (e.g. `immich`) if they warn.
- **Jellyfin** major versions convert the database one-way. Remove third-party plugins first (reinstall versions built for the new release).
- **Paperless** is on SQLite; don't set `PAPERLESS_DBENGINE`.
- **Sonarr** stays on the `nixpkgs-sonarr4` pin until Sonarr 5 is stable.
- **AudioBookshelf** is pinned by `nixpkgs-audiobookshelf` until the `nixos-26.11` channel has 3.0.1 or later. Then drop the input and the `package` line in `modules/audiobookshelf.nix`; `nix flake update` alone won't move it.
- **Container images** that share Gluetun's network must be pulled with Gluetun stopped (see `docs/bootstrap.md`).
- Rolling back NixOS doesn't roll back migrated data. Restore from the snapshot or dumps if needed.

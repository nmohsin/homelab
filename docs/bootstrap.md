# Bootstrap (Fresh NixOS Install)

Quote every flake ref (`'.#homelab'`): zsh treats `#` as a glob.

## Server

1. Install NixOS with the default config
2. Set a minimal `/etc/nixos/configuration.nix` with openssh, git, and your SSH key
3. `sudo nixos-rebuild switch`
4. SSH in and clone this repo to `~/homelab`
5. Copy `/etc/nixos/hardware-configuration.nix` into the repo root
6. Set `networking.hostId` in `modules/zfs.nix`:
   ```bash
   head -c 8 /etc/machine-id
   ```
7. Add the new host's age recipient to `.sops.yaml` (derived from `/etc/ssh/ssh_host_ed25519_key.pub` with `ssh-to-age`), then run `just sops-update` on the workstation and push
8. Create the secrets that don't exist yet, e.g. the Storyteller key:
   ```bash
   sops secrets/storyteller.yaml   # add: storyteller_secret_key: <output of openssl rand -base64 32>
   ```
9. `sudo nixos-rebuild switch --flake '.#homelab'`
10. Create the ZFS pool and datasets:
    ```bash
    sudo zpool create -o ashift=12 tank raidz1 /dev/disk/by-id/<disk1> <disk2> <disk3> <disk4>
    sudo zfs set mountpoint=/data tank
    sudo zfs create tank/downloads
    sudo zfs create tank/immich
    ```
11. Turn on auto-snapshots, excluding downloads:
    ```bash
    sudo zfs set com.sun:auto-snapshot=true tank
    sudo zfs set com.sun:auto-snapshot=false tank/downloads
    ```
12. Create media directories with correct permissions:
    ```bash
    sudo mkdir -p /data/downloads /data/media/tv /data/media/movies /data/media/books /data/media/audiobooks /data/qbittorrent/config
    sudo chown -R root:media /data/downloads /data/media/tv /data/media/movies /data/media/books /data/media/audiobooks
    sudo chmod -R 775 /data/downloads /data/media/tv /data/media/movies /data/media/books /data/media/audiobooks
    sudo chmod g+s /data/downloads /data/media/tv /data/media/movies /data/media/books /data/media/audiobooks
    ```
13. Authenticate Tailscale:
    ```bash
    sudo tailscale up --ssh
    ```
14. Pull the images of containers that share Gluetun's network **before** Gluetun starts (pulls fail through the VPN). Use the tags in `modules/downloads.nix`:
    ```bash
    sudo systemctl stop docker-gluetun
    sudo docker pull lscr.io/linuxserver/qbittorrent:5.3.1
    sudo docker pull tmmrtn/mousehole:0.6.0
    sudo systemctl start docker-gluetun
    ```
15. Set user passwords:
    ```bash
    sudo passwd nadeem
    sudo passwd fiifii
    ```
16. Rebuild once more to confirm everything starts cleanly: `just deploy`

## Web UI setup (not in Nix)

- Sonarr, Radarr, Readarr: Settings > Download Clients > Remote Path Mappings. Host `localhost`, Remote `/downloads`, Local `/data/downloads`
- Prowlarr: add indexers and sync to Sonarr/Radarr
- Seerr: connect Sonarr, Radarr and Jellyfin
- Mousehole: paste the MAM `mam_id` cookie (the MAM session must allow setting the dynamic seedbox IP)
- Immich: create the admin account first, then turn on the storage template, add other users and give each a storage label
- AudioBookshelf: add libraries
- RaveBSD: qBittorrent at `http://localhost:8080`, Z-Lib/Mobilism credentials under Libraries
- Grafana: import dashboards (1860, 14282, 12530); Uptime Kuma: add monitors

## Workstation (Mac)

See "Working on this repo" in the README: Homebrew tools, the age key from Bitwarden, and a `moyfii` SSH alias pointing at the server's LAN address.

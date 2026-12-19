---
paths:
  - "modules/downloads.nix"
  - "secrets/protonvpn.conf"
  - "docs/protonvpn.md"
---

# VPN, qBittorrent and Mousehole

- qBittorrent, qbit-port-sync and Mousehole use `--network=container:gluetun`, so all their traffic
  exits through ProtonVPN. Their web ports are published on the Gluetun container.
- Gluetun starts after `tailscaled`. If WireGuard comes up first it claims routes Tailscale needs.
- ProtonVPN WireGuard configs need manual edits before encrypting: remove the `DNS` line, remove the
  IPv6 address from `Address`, uncomment the IPv6 endpoint. `AllowedIPs` must exclude `100.64.0.0/10`
  (Tailscale CGNAT); including it breaks Tailscale. See `docs/protonvpn.md`.
- Image pulls fail through the VPN. On a fresh setup or a tag bump for qBittorrent or Mousehole,
  pre-pull with Gluetun stopped:
  `sudo systemctl stop docker-gluetun && sudo docker pull <image> && sudo systemctl start docker-gluetun`
- Don't set qBittorrent's listening port in its UI and don't add UPnP port setters. qbit-port-sync
  pushes Gluetun's forwarded port into qBittorrent whenever it changes and would fight them.
- `VPN_PORT_FORWARDING_STATUS_FILE` must stay inside `/tmp/gluetun/` (the shared mount), or
  qbit-port-sync can't see updates.
- qbit-port-sync relies on qBittorrent's "Bypass authentication for clients on localhost" (default on
  in the LSIO image). If that is turned off, add `QBIT_USER`/`QBIT_PASS` from sops.
- qBittorrent downloads to `/downloads` in the container, which is `/data/downloads` on the host.
- Mousehole keeps MyAnonaMouse's dynamic seedbox IP equal to Gluetun's egress IP. Its state (MAM
  cookie) is in `/var/lib/mousehole`, pasted once via its web UI. The MAM session must allow setting
  the dynamic seedbox IP, and MAM locks sessions to an ASN: switching VPN provider needs a new session.

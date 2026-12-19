---
name: nix-debug
description: Debug the homelab server (moyfii) via SSH. Runs diagnostic commands remotely to investigate service issues, check logs, inspect containers, and verify system state. Use when troubleshooting any homelab problem.
when_to_use: Use proactively when the user mentions something is broken, not working, erroring, down, unreachable, or asks to check logs, status, or health of any homelab service. Also use when the user says things like "what's wrong with", "why is X not working", "check if X is running", or "look at the logs for X".
allowed-tools: Bash(ssh moyfii *)
---

## Instructions

You can run commands on moyfii via `ssh moyfii <command>`. The alias points at moyfii's LAN address, so it only works from the home network; Tailscale SSH policy blocks the Mac. If the connection times out, tell the user rather than retrying the Tailscale hostname.

### Commands you can run directly

These do NOT require sudo:

```bash
# Service status
ssh moyfii systemctl status <service>
ssh moyfii systemctl list-units --failed

# Logs (most services)
ssh moyfii journalctl -u <service> --no-pager -n 50
ssh moyfii journalctl -u <service> --no-pager --since '1 hour ago'

# Docker
ssh moyfii docker ps
ssh moyfii docker ps -a
ssh moyfii docker logs <container> --tail 50
ssh moyfii docker inspect <container>

# Network
ssh moyfii ss -tlnp
ssh moyfii curl -s http://localhost:<port>

# Disk / ZFS (read-only)
ssh moyfii df -h
ssh moyfii zfs list
ssh moyfii zfs list -t snapshot

# General
ssh moyfii uptime
ssh moyfii free -h
ssh moyfii uname -r
```

### Finding unit names

Native services run as `<name>.service`; containers as `docker-<name>.service` with container name `<name>`. List them with:

```bash
ssh moyfii systemctl list-units --type=service --no-pager
ssh moyfii docker ps --format '{{.Names}}'
```

Containers that share Gluetun's network (`qbittorrent`, `qbit-port-sync`, `mousehole`) fail together when `gluetun` is unhealthy.

### Commands that need sudo

These require sudo and you CANNOT run them via SSH. Instead, ask the user to run the command in their own terminal and paste the output:

- `sudo journalctl -u <service>` (when permission denied on specific units)
- `sudo zpool status`
- `sudo zpool scrub tank`
- `sudo systemctl restart <service>`
- `sudo systemctl stop/start <service>`
- `sudo docker pull <image>`
- `sudo nixos-rebuild switch --refresh --flake 'github:nmohsin/homelab#homelab'` (always single-quote flake refs; the user's shell is zsh)
- `sudo nix-collect-garbage -d`

Format your request like:
> Can you run this on moyfii and paste the output?
> ```
> sudo zpool status
> ```

### Debugging workflow

1. Start with `systemctl status` and recent logs for the affected service
2. For Docker services, also check `docker ps -a` (container might be restarting) and `docker logs`
3. Check if dependent services are healthy (e.g., Gluetun before qBittorrent)
4. Check disk space and ZFS pool health if I/O related
5. Check network connectivity with `curl` to the service port

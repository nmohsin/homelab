---
name: nix-add-service
description: Scaffold a new service in the homelab NixOS config. Adds port to flake.nix, creates/extends module, opens firewall on tailscale0, adds Homepage widget, updates README.md, test-builds on moyfii. Use when adding a new service.
argument-hint: "[service-name]"
arguments: service
---

## Checklist

Follow every step. Do not skip docs or Homepage.

### 1. Add port to `flake.nix`

Add an entry to `specialArgs.ports` in `flake.nix`. Use the service's default port. Example:

```nix
ports = {
  # ... existing ports ...
  $service = <port>;
};
```

### 2. Create or extend a module in `modules/`

Ask the user: Docker container or native NixOS service?

**Docker** — use `virtualisation.oci-containers.containers`:

```nix
{ ports, ... }:
{
  virtualisation.oci-containers.containers.$service = {
    image = "<image>";
    volumes = [ "/var/lib/$service:/data" ];
    ports = [ "${toString ports.$service}:${toString ports.$service}" ];
    extraOptions = [ ];
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.$service ];
}
```

IMPORTANT: Never use `--restart` flags — NixOS manages restarts via systemd.

**Native NixOS** — enable the service module. If the module doesn't ship its own hardening (check its source; Nextcloud, Paperless and Immich do), add the baseline:

```nix
{ ports, ... }:
{
  services.$service.enable = true;

  systemd.services.$service = {
    serviceConfig = {
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
      ReadWritePaths = [ "/var/lib/$service" ];
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.$service ];
}
```

If the service needs ZFS data, add `after = [ "zfs-import-tank.service" ];`.

### 3. Import the module (if new file)

If you created a new module file, add it to the imports in `configuration.nix`.

### 4. Add Homepage widget in `modules/homepage.nix`

Add an entry to the appropriate category in `servicesYaml`. Follow the existing pattern exactly:

```yaml
- ServiceName:
    icon: servicename.png
    href: http://${host}:${toString ports.$service}
    description: Short description
    ping: http://${host}:${toString ports.$service}
```

### 5. Update `README.md`

- Add the service to the **network topology** ASCII diagram
- Add a row to the **Port reference** table (sorted alphabetically), with its data path and backend in Notes
- Add the module to **File structure**
- If the service has any operational notes, add them under Procedures

### 6. Record gotchas

Add anything non-obvious learned during setup to the matching file in `.claude/rules/` (usually `services.md`). Add it to `CLAUDE.md` only if it applies to every session. If the service has setup done outside Nix (web UI config, a dataset, a secret), add the steps to `docs/bootstrap.md`.

### 7. Test-build on moyfii

Run `just check` from the repo root. It copies the working tree to moyfii and runs `nixos-rebuild build` (no sudo, nothing is switched). Fix any evaluation or build errors before committing. Formatting is handled by the project hook; fix anything statix reports.

### 8. Deploy

Commit on a branch, or on `main` only if the user wants it live at the next 07:00 auto-upgrade. If the service needs one-time setup first (a ZFS dataset, a sops secret, an image pre-pull for containers sharing Gluetun's network), give the user those commands, then the deploy command for moyfii:

```bash
sudo nixos-rebuild switch --refresh --flake 'github:nmohsin/homelab/<branch-or-commit>#homelab'
```

Always single-quote the flake ref (zsh globbing).

### 9. Remind about Uptime Kuma

Tell the user: "Add a monitor in Uptime Kuma (`http://moyfii.tail083295.ts.net:3001`) for the new service. Use the Tailscale FQDN as the URL. If the service returns non-200 at root, use a `/ping` or `/health` endpoint."

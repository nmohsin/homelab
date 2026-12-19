{ ports, ... }:
let
  inherit (import ../lib/hardening.nix) hardened;
in
{
  services = {
    jellyfin.enable = true;
    seerr.enable = true; # Media requests (formerly Jellyseerr)
  };

  systemd.services = {
    # The Jellyfin module ships its own hardening (including ProtectSystem = true).
    # We add a private /tmp, hide /home, and give it read-only access to the library.
    jellyfin = {
      after = [ "zfs-mount.service" ];
      serviceConfig = {
        NoNewPrivileges = true;
        PrivateTmp = true;
        ProtectHome = true;
        ReadWritePaths = [
          "/var/lib/jellyfin"
          "/var/cache/jellyfin"
        ];
        ReadOnlyPaths = [ "/data/media" ];
      };
    };

    seerr.serviceConfig = hardened [ "/var/lib/jellyseerr" ];
  };

  users.users.jellyfin.extraGroups = [ "media" ];

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    ports.jellyfin
    ports.seerr
  ];
}

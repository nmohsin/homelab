{ ports, ... }:
let
  inherit (import ../lib/hardening.nix) hardened;
in
{
  services.audiobookshelf = {
    enable = true;
    host = "0.0.0.0";
    port = ports.audiobookshelf;
  };

  users.users.audiobookshelf.extraGroups = [ "media" ];

  systemd.services.audiobookshelf = {
    after = [ "zfs-mount.service" ];
    serviceConfig = hardened [
      "/var/lib/audiobookshelf"
      "/data/media"
    ];
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.audiobookshelf ];
}

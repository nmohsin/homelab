{ audiobookshelf3, ports, ... }:
let
  inherit (import ../lib/systemd.nix) hardened needsData;
in
{
  services.audiobookshelf = {
    enable = true;
    package = audiobookshelf3;
    host = "0.0.0.0";
    port = ports.audiobookshelf;
  };

  users.users.audiobookshelf.extraGroups = [ "media" ];

  systemd.services.audiobookshelf = needsData // {
    serviceConfig = hardened [
      "/var/lib/audiobookshelf"
      "/data/media"
    ];
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.audiobookshelf ];
}

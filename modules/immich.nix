{ ports, ... }:
let
  inherit (import ../lib/systemd.nix) needsData;
in
{
  # The module sets up its own PostgreSQL database, Redis instance and systemd hardening.
  services.immich = {
    enable = true;
    host = "0.0.0.0";
    port = ports.immich;
    mediaLocation = "/data/immich";
  };

  # /data/immich is its own ZFS dataset. Fail to start if it isn't mounted,
  # so uploads can't land in the parent dataset or on the root disk.
  systemd.services.immich-server = needsData // {
    unitConfig.AssertPathIsMountPoint = "/data/immich";
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.immich ];
}

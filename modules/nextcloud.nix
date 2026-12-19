{
  ports,
  pkgs,
  tailnetHost,
  ...
}:
let
  inherit (import ../lib/systemd.nix) needsData;
in
{
  services.nextcloud = {
    enable = true;
    package = pkgs.nextcloud35;
    hostName = tailnetHost;
    home = "/data/nextcloud";
    maxUploadSize = "10G";
    configureRedis = true;

    config = {
      dbtype = "pgsql";
    };

    database.createLocally = true;

    settings = {
      overwriteprotocol = "http";
      trusted_domains = [
        tailnetHost
        "moyfii"
      ];
      default_phone_region = "US";
      maintenance_window_start = 4;
      log_type = "file";
    };

    phpOptions."opcache.interned_strings_buffer" = "16";
  };

  services.nginx.virtualHosts.${tailnetHost} = {
    listen = [
      {
        addr = "0.0.0.0";
        port = ports.nextcloud;
      }
    ];
  };

  # Nextcloud's files live on ZFS at /data/nextcloud (the module creates the directory).
  systemd.services = {
    nextcloud-setup = needsData;
    phpfpm-nextcloud = needsData;
    nextcloud-cron = needsData;
    nginx = needsData;
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.nextcloud ];
}

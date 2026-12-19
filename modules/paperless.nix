{ config, ports, ... }:
let
  inherit (import ../lib/systemd.nix) needsData;
in
{
  services.paperless = {
    enable = true;
    port = ports.paperless;
    address = "0.0.0.0";
    dataDir = "/data/paperless/data";
    consumptionDir = "/data/paperless/consume";
    consumptionDirIsPublic = true;
    settings = {
      PAPERLESS_TIME_ZONE = config.time.timeZone;
      PAPERLESS_OCR_LANGUAGE = "eng";
      PAPERLESS_CONSUMER_POLLING_INTERVAL = 30;
      PAPERLESS_CONSUMER_RECURSIVE = true;
      PAPERLESS_CONSUMER_SUBDIRS_AS_TAGS = true;
    };
  };

  # Paperless's files live on ZFS under /data/paperless. The module creates dataDir and
  # consumptionDir itself (consume is world-writable because consumptionDirIsPublic is set).
  systemd.services = {
    paperless-scheduler = needsData;
    paperless-consumer = needsData;
    paperless-web = needsData;
    paperless-task-queue = needsData;
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.paperless ];
}

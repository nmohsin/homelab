{ config, ports, ... }:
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
    paperless-scheduler.after = [ "zfs-mount.service" ];
    paperless-consumer.after = [ "zfs-mount.service" ];
    paperless-web.after = [ "zfs-mount.service" ];
    paperless-task-queue.after = [ "zfs-mount.service" ];
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.paperless ];
}

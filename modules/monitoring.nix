{
  config,
  lib,
  ports,
  tailnetHost,
  ...
}:
let
  # Metrics for one arr app (sonarr, radarr, ...), served by exportarr on its own port.
  exportarrFor =
    app: port:
    lib.nameValuePair "exportarr-${app}" {
      enable = true;
      inherit port;
      url = "http://localhost:${toString ports.${app}}";
      apiKeyFile = config.sops.secrets."${app}_api_key".path;
    };

  # A Prometheus scrape job for a metrics endpoint on this machine.
  scrapeLocal = name: port: {
    job_name = name;
    static_configs = [ { targets = [ "localhost:${toString port}" ]; } ];
  };
in
{
  services.prometheus = {
    enable = true;
    port = ports.prometheus;

    exporters = {
      node = {
        enable = true;
        port = ports.nodeExporter;
        enabledCollectors = [
          "zfs"
          "systemd"
        ];
      };
    }
    # exportarr-sonarr, exportarr-radarr, ... one per entry in ports.exportarr.
    // lib.mapAttrs' exportarrFor ports.exportarr;

    scrapeConfigs = [
      (scrapeLocal "node" ports.nodeExporter)
      (scrapeLocal "cadvisor" ports.cadvisor)
    ]
    ++ lib.mapAttrsToList scrapeLocal ports.exportarr;
  };

  services.grafana = {
    enable = true;
    settings.security.secret_key = "SW2YcwTIb9zpOOhoPsMm";
    settings.server = {
      http_addr = "0.0.0.0";
      http_port = ports.grafana;
      domain = tailnetHost;
    };
    provision = {
      enable = true;
      datasources.settings.datasources = [
        {
          name = "Prometheus";
          type = "prometheus";
          url = "http://localhost:${toString ports.prometheus}";
          isDefault = true;
          jsonData.timeInterval = "60s";
        }
      ];
    };
  };

  virtualisation.oci-containers.containers = {
    uptime-kuma = {
      image = "louislam/uptime-kuma:1";
      volumes = [
        "/var/lib/uptime-kuma:/app/data"
        "/etc/resolv.conf:/etc/resolv.conf:ro"
      ];
      extraOptions = [ "--network=host" ];
    };
    cadvisor = {
      image = "gcr.io/cadvisor/cadvisor:v0.49.2";
      volumes = [
        "/:/rootfs:ro"
        "/var/run:/var/run:ro"
        "/sys:/sys:ro"
        "/var/lib/docker:/var/lib/docker:ro"
        "/dev/disk/:/dev/disk:ro"
      ];
      ports = [ "${toString ports.cadvisor}:8080" ];
      extraOptions = [
        "--privileged"
        "--device=/dev/kmsg"
      ];
    };
  };

  systemd.services."docker-uptime-kuma" = {
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    ports.uptimeKuma
    ports.prometheus
    ports.grafana
  ];
}

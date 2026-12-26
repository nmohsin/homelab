{
  pkgs,
  ports,
  tailnetHost,
  ...
}:
let
  # One dashboard tile. Homepage links to the service and pings the same URL for its status dot.
  tile = name: icon: port: description: {
    ${name} = {
      inherit icon description;
      href = "http://${tailnetHost}:${toString port}";
      ping = "http://${tailnetHost}:${toString port}";
    };
  };

  # Groups appear in the order listed in settings.yaml below; tiles in the order listed here.
  services = [
    {
      Media = [
        (tile "Jellyfin" "jellyfin.png" ports.jellyfin "Media server")
        (tile "Seerr" "seerr.png" ports.seerr "Media requests")
        (tile "Sonarr" "sonarr.png" ports.sonarr "TV shows")
        (tile "Radarr" "radarr.png" ports.radarr "Movies")
        (tile "Prowlarr" "prowlarr.png" ports.prowlarr "Indexers")
        (tile "Bazarr" "bazarr.png" ports.bazarr "Subtitles")
      ];
    }
    {
      Books = [
        # RaveBSD isn't in Homepage's icon set, so this is the app's own favicon, pinned to a release.
        (tile "RaveBSD"
          "https://raw.githubusercontent.com/idleendeavor/ravebsd/v2.1.0/public/img/favicon.png"
          ports.ravebsd
          "Book and audiobook search"
        )
        (tile "AudioBookshelf" "audiobookshelf.png" ports.audiobookshelf "Audiobook and podcast server")
        (tile "Storyteller" "storyteller.png" ports.storyteller "Narrated ebook sync")
        (tile "Readarr" "readarr.png" ports.readarr "Ebook and audiobook downloader")
      ];
    }
    {
      Downloads = [
        (tile "qBittorrent" "qbittorrent.png" ports.qbittorrent "Torrent client (via ProtonVPN)")
        (tile "Mousehole" "mdi-mouse" ports.mousehole "MAM dynamic seedbox IP updater")
        (tile "FlareSolverr" "flaresolverr.png" ports.flaresolverr "Cloudflare bypass")
      ];
    }
    {
      Documents = [
        (tile "Paperless-ngx" "paperless-ngx.png" ports.paperless "Document management")
        (tile "Nextcloud" "nextcloud.png" ports.nextcloud "File sync and sharing")
        (tile "Immich" "immich.png" ports.immich "Photo and video backup")
        (tile "Stirling PDF" "stirling-pdf.png" ports.stirlingPdf "PDF tools")
      ];
    }
    {
      Monitoring = [
        (tile "Uptime Kuma" "uptime-kuma.png" ports.uptimeKuma "Service uptime monitoring")
        (tile "Grafana" "grafana.png" ports.grafana "Metrics dashboards")
        (tile "Prometheus" "prometheus.png" ports.prometheus "Metrics collection")
      ];
    }
  ];

  # JSON is valid YAML, so Nix data can be written out with toJSON.
  servicesYaml = pkgs.writeText "homepage-services.yaml" (builtins.toJSON services);

  settingsYaml = pkgs.writeText "homepage-settings.yaml" ''
    title: moyfii
    theme: dark
    color: slate
    headerStyle: clean
    hideVersion: true
    language: en
    layout:
      Media:
      Books:
      Downloads:
      Documents:
      Monitoring:
        style: row
        columns: 3
  '';

  widgetsYaml = pkgs.writeText "homepage-widgets.yaml" ''
    - datetime:
        text_size: xl
        format:
          timeStyle: short
          dateStyle: short
  '';
in
{
  # Write config as real files (not symlinks) so Homepage can write alongside them.
  # cp -f overwrites on every rebuild so Nix config stays the source of truth.
  system.activationScripts.homepage-config.text = ''
    mkdir -p /var/lib/homepage
    cp -f ${servicesYaml} /var/lib/homepage/services.yaml
    cp -f ${settingsYaml} /var/lib/homepage/settings.yaml
    cp -f ${widgetsYaml} /var/lib/homepage/widgets.yaml
    touch /var/lib/homepage/bookmarks.yaml
    touch /var/lib/homepage/docker.yaml
    touch /var/lib/homepage/custom.css
    touch /var/lib/homepage/custom.js
  '';

  virtualisation.oci-containers.containers.homepage = {
    image = "ghcr.io/gethomepage/homepage:latest";
    environment = {
      HOMEPAGE_ALLOWED_HOSTS = "moyfii:${toString ports.homepage},${tailnetHost}:${toString ports.homepage}";
    };
    volumes = [
      "/var/lib/homepage:/app/config"
      "/etc/resolv.conf:/etc/resolv.conf:ro"
    ];
    extraOptions = [ "--network=host" ];
  };

  # Ensure Homepage starts after Tailscale so MagicDNS is available for ping checks.
  systemd.services."docker-homepage" = {
    after = [ "tailscaled.service" ];
    wants = [ "tailscaled.service" ];
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.homepage ];
}

{
  config,
  pkgs,
  ports,
  ...
}:
let
  host = "moyfii.tail083295.ts.net";

  servicesYaml = pkgs.writeText "homepage-services.yaml" ''
    - Media:
        - Jellyfin:
            icon: jellyfin.png
            href: http://${host}:${toString ports.jellyfin}
            description: Media server
            ping: http://${host}:${toString ports.jellyfin}
        - Seerr:
            icon: jellyseerr.png
            href: http://${host}:${toString ports.jellyseerr}
            description: Media requests
            ping: http://${host}:${toString ports.jellyseerr}
        - Sonarr:
            icon: sonarr.png
            href: http://${host}:${toString ports.sonarr}
            description: TV shows
            ping: http://${host}:${toString ports.sonarr}
        - Radarr:
            icon: radarr.png
            href: http://${host}:${toString ports.radarr}
            description: Movies
            ping: http://${host}:${toString ports.radarr}
        - Prowlarr:
            icon: prowlarr.png
            href: http://${host}:${toString ports.prowlarr}
            description: Indexers
            ping: http://${host}:${toString ports.prowlarr}
        - Bazarr:
            icon: bazarr.png
            href: http://${host}:${toString ports.bazarr}
            description: Subtitles
            ping: http://${host}:${toString ports.bazarr}
    - Books:
        - RaveBSD:
            icon: mdi-book-search
            href: http://${host}:${toString ports.ravebsd}
            description: Book and audiobook search
            ping: http://${host}:${toString ports.ravebsd}
        - AudioBookshelf:
            icon: audiobookshelf.png
            href: http://${host}:${toString ports.audiobookshelf}
            description: Audiobook and podcast server
            ping: http://${host}:${toString ports.audiobookshelf}
        - Storyteller:
            icon: mdi-book-play
            href: http://${host}:${toString ports.storyteller}
            description: Narrated ebook sync
            ping: http://${host}:${toString ports.storyteller}
        - Readarr:
            icon: readarr.png
            href: http://${host}:${toString ports.readarr}
            description: Ebook and audiobook downloader
            ping: http://${host}:${toString ports.readarr}
    - Downloads:
        - qBittorrent:
            icon: qbittorrent.png
            href: http://${host}:${toString ports.qbittorrent}
            description: Torrent client (via ProtonVPN)
            ping: http://${host}:${toString ports.qbittorrent}
        - Mousehole:
            icon: mdi-mouse
            href: http://${host}:${toString ports.mousehole}
            description: MAM dynamic seedbox IP updater
            ping: http://${host}:${toString ports.mousehole}
        - FlareSolverr:
            icon: flaresolverr.png
            href: http://${host}:${toString ports.flaresolverr}
            description: Cloudflare bypass
            ping: http://${host}:${toString ports.flaresolverr}
    - Documents:
        - Paperless-ngx:
            icon: paperless-ngx.png
            href: http://${host}:${toString ports.paperless}
            description: Document management
            ping: http://${host}:${toString ports.paperless}
        - Nextcloud:
            icon: nextcloud.png
            href: http://${host}:${toString ports.nextcloud}
            description: File sync and sharing
            ping: http://${host}:${toString ports.nextcloud}
        - Immich:
            icon: immich.png
            href: http://${host}:${toString ports.immich}
            description: Photo and video backup
            ping: http://${host}:${toString ports.immich}
        - Stirling PDF:
            icon: stirling-pdf.png
            href: http://${host}:${toString ports.stirlingPdf}
            description: PDF tools
            ping: http://${host}:${toString ports.stirlingPdf}
    - Monitoring:
        - Uptime Kuma:
            icon: uptime-kuma.png
            href: http://${host}:${toString ports.uptimekuma}
            description: Service uptime monitoring
            ping: http://${host}:${toString ports.uptimekuma}
        - Grafana:
            icon: grafana.png
            href: http://${host}:${toString ports.grafana}
            description: Metrics dashboards
            ping: http://${host}:${toString ports.grafana}
        - Prometheus:
            icon: prometheus.png
            href: http://${host}:${toString ports.prometheus}
            description: Metrics collection
            ping: http://${host}:${toString ports.prometheus}
  '';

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
      HOMEPAGE_ALLOWED_HOSTS = "moyfii:${toString ports.homepage},${host}:${toString ports.homepage}";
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

{
  config,
  containerUid,
  pkgs,
  ports,
  tailnetHost,
  ...
}:
let
  inherit (import ../lib/systemd.nix) needsData;
in
{
  # The ProtonVPN WireGuard config, decrypted at boot and mounted into Gluetun.
  sops.secrets.protonvpn_conf = {
    sopsFile = ../secrets/protonvpn.conf;
    format = "binary";
    path = "/etc/secrets/protonvpn.conf";
    mode = "0600";
  };

  # Gluetun holds the VPN tunnel. qBittorrent, qbit-port-sync and Mousehole join its network
  # namespace (--network=container:gluetun), so their traffic can only leave through ProtonVPN.
  virtualisation.oci-containers.containers = {
    gluetun = {
      image = "ghcr.io/qdm12/gluetun:v3.41.3";
      environment = {
        VPN_SERVICE_PROVIDER = "custom";
        VPN_TYPE = "wireguard";
        VPN_PORT_FORWARDING = "on";
        VPN_PORT_FORWARDING_PROVIDER = "protonvpn";
        VPN_PORT_FORWARDING_STATUS_FILE = "/tmp/gluetun/forwarded_port";
      };
      volumes = [
        "${config.sops.secrets.protonvpn_conf.path}:/gluetun/wireguard/wg0.conf:ro"
        "/var/lib/gluetun:/tmp/gluetun"
      ];
      ports = [
        "${toString ports.qbittorrent}:${toString ports.qbittorrent}"
        "${toString ports.mousehole}:${toString ports.mousehole}"
      ];
      extraOptions = [
        "--cap-add=NET_ADMIN"
        "--device=/dev/net/tun"
      ];
    };

    qbittorrent = {
      image = "lscr.io/linuxserver/qbittorrent:5.3.1";
      environment = {
        PUID = toString containerUid;
        PGID = toString config.users.groups.media.gid;
        TZ = config.time.timeZone;
        WEBUI_PORT = toString ports.qbittorrent;
      };
      volumes = [
        "/data/downloads:/downloads"
        "/data/media/audiobooks:/audiobooks"
        "/data/media/books:/books"
        "/data/qbittorrent/config:/config"
      ];
      extraOptions = [
        "--network=container:gluetun"
      ];
      dependsOn = [ "gluetun" ];
    };

    # Watches Gluetun's forwarded_port file and syncs qBittorrent's listen port via WebAPI.
    # Shares gluetun's netns so it reaches qBittorrent as localhost (bypass-auth works).
    qbit-port-sync = {
      image = "ghcr.io/hononeko/qbit-gluetun-sync:latest";
      environment = {
        QBIT_ADDR = "http://localhost:${toString ports.qbittorrent}";
        PORT_FILE = "/tmp/gluetun/forwarded_port";
      };
      volumes = [
        "/var/lib/gluetun:/tmp/gluetun:ro"
      ];
      extraOptions = [
        "--network=container:gluetun"
      ];
      dependsOn = [
        "gluetun"
        "qbittorrent"
      ];
    };

    # Keeps MyAnonaMouse's dynamic seedbox IP in sync with Gluetun's egress IP.
    # Must share gluetun's netns so update requests originate from the VPN IP
    # that MAM should register — otherwise the reported IP diverges from
    # qBittorrent's traffic and MAM flags the session.
    mousehole = {
      image = "tmmrtn/mousehole:0.6.0";
      environment = {
        TZ = config.time.timeZone;
        MOUSEHOLE_PORT = toString ports.mousehole;
        MOUSEHOLE_UPDATE_INTERVAL_SECONDS = "300";
        MOUSEHOLE_ALLOWED_HOSTS = "${tailnetHost}:${toString ports.mousehole},localhost:${toString ports.mousehole}";
        # Mousehole >=0.5.0 refuses to boot without auth unless explicitly opted out.
        # Access to the UI is already gated by tailscale0 (same trust model as qBittorrent).
        MOUSEHOLE_INSECURE_ALLOW_NO_AUTH = "true";
      };
      volumes = [
        "/var/lib/mousehole:/var/lib/mousehole"
      ];
      extraOptions = [
        "--network=container:gluetun"
      ];
      dependsOn = [ "gluetun" ];
    };
  };

  # qBittorrent keeps its config and downloads on /data. A crash can leave a stale lockfile
  # that stops it from starting, so remove it first.
  systemd.services.docker-qbittorrent = needsData // {
    serviceConfig.ExecStartPre = [
      "-${pkgs.coreutils}/bin/rm -f /data/qbittorrent/config/qBittorrent/lockfile"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/gluetun 0755 root root -"
    "d /var/lib/mousehole 0755 root root -"
  ];

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    ports.qbittorrent
    ports.mousehole
  ];
}

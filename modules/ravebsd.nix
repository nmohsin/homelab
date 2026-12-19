{
  config,
  containerUid,
  ports,
  ...
}:
let
  inherit (import ../lib/systemd.nix) needsData;
in
{
  virtualisation.oci-containers.containers.ravebsd = {
    image = "ghcr.io/idleendeavor/ravebsd:latest";
    environment = {
      PORT = toString ports.ravebsd;
    };
    volumes = [
      "/var/lib/ravebsd:/data"
      "/data/media/books:/books"
      "/data/media/audiobooks:/audiobooks"
      "/data/downloads:/downloads"
    ];
    extraOptions = [
      "--network=host"
      "--user=${toString containerUid}:${toString config.users.groups.media.gid}"
      "--shm-size=512m"
      "--security-opt=seccomp=${./files/seccomp-chromium.json}"
    ];
  };

  # Shelves books into /data/media.
  systemd.services.docker-ravebsd = needsData;

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.ravebsd ];

  # Owned by the container's UID so RaveBSD can write its state here.
  systemd.tmpfiles.rules = [
    "d /var/lib/ravebsd 0755 ${toString containerUid} media -"
  ];
}

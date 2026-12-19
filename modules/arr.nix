{
  config,
  lib,
  ports,
  pkgs,
  sonarr4,
  ...
}:
let
  inherit (import ../lib/hardening.nix) hardened;

  # Every arr app has an API key in the same sops file. Recyclarr and exportarr read them.
  arrApps = [
    "sonarr"
    "radarr"
    "readarr"
    "prowlarr"
    "bazarr"
  ];

  # Sonarr, Radarr and Readarr write files the media group must be able to edit.
  groupWritable = {
    UMask = lib.mkForce "0002";
  };

  recyclarrConfig = pkgs.writeText "recyclarr.yml" ''
    sonarr:
      tv:
        base_url: !secret sonarr_url
        api_key: !secret sonarr_api_key
        quality_definition:
          type: series
        quality_profiles:
          - trash_id: 72dae194fc92bf828f32cde7744e51a1
            reset_unmatched_scores:
              enabled: true

    radarr:
      movies:
        base_url: !secret radarr_url
        api_key: !secret radarr_api_key
        quality_definition:
          type: movie
        quality_profiles:
          - trash_id: d1d67249d3890e49bc12e275d989a7e9
            reset_unmatched_scores:
              enabled: true
  '';
in
{
  # Creates sonarr_api_key, radarr_api_key, ... from the list above.
  # mode 0444 because exportarr runs as a DynamicUser and can't be named as an owner.
  sops.secrets = lib.genAttrs (map (app: "${app}_api_key") arrApps) (_: {
    sopsFile = ../secrets/arr-api-keys.yaml;
    mode = "0444";
  });

  services = {
    prowlarr.enable = true;
    sonarr = {
      enable = true;
      package = sonarr4;
    };
    radarr.enable = true;
    readarr.enable = true;
    bazarr.enable = true;
  };

  # Services that read or write /data wait for the ZFS datasets to be mounted.
  systemd.services = {
    prowlarr.serviceConfig = hardened [ "/var/lib/prowlarr" ];

    sonarr = {
      after = [ "zfs-mount.service" ];
      serviceConfig =
        hardened [
          "/var/lib/sonarr"
          "/data/downloads"
          "/data/media/tv"
        ]
        // groupWritable;
    };

    radarr = {
      after = [ "zfs-mount.service" ];
      serviceConfig =
        hardened [
          "/var/lib/radarr"
          "/data/downloads"
          "/data/media/movies"
        ]
        // groupWritable;
    };

    readarr = {
      after = [ "zfs-mount.service" ];
      serviceConfig =
        hardened [
          "/var/lib/readarr"
          "/data/downloads"
          "/data/media/books"
          "/data/media/audiobooks"
        ]
        // groupWritable;
    };

    # The Bazarr module ships its own hardening with ProtectSystem = "full".
    # We only tighten that to "strict" and list the paths it may write.
    bazarr = {
      after = [ "zfs-mount.service" ];
      serviceConfig = {
        ProtectSystem = lib.mkForce "strict";
        ReadWritePaths = [
          "/var/lib/bazarr"
          "/data/media/tv"
          "/data/media/movies"
        ];
      }
      // groupWritable;
    };
  };

  users.users = {
    sonarr.extraGroups = [ "media" ];
    radarr.extraGroups = [ "media" ];
    readarr.extraGroups = [ "media" ];
    bazarr.extraGroups = [ "media" ];
  };

  # Recyclarr's config references secrets.yml, which is written here because it holds API keys.
  system.activationScripts.recyclarr-config = {
    deps = [ "setupSecrets" ];
    text = ''
      mkdir -p /var/lib/recyclarr
      cp ${recyclarrConfig} /var/lib/recyclarr/recyclarr.yml
      cat > /var/lib/recyclarr/secrets.yml <<SECRETS
      sonarr_url: http://localhost:${toString ports.sonarr}
      sonarr_api_key: $(cat ${config.sops.secrets.sonarr_api_key.path})
      radarr_url: http://localhost:${toString ports.radarr}
      radarr_api_key: $(cat ${config.sops.secrets.radarr_api_key.path})
      SECRETS
      # The Recyclarr image runs as 1000:1000.
      chown -R 1000:1000 /var/lib/recyclarr
    '';
  };

  virtualisation.oci-containers.containers = {
    recyclarr = {
      image = "ghcr.io/recyclarr/recyclarr:8.8.1";
      volumes = [
        "/var/lib/recyclarr:/config"
        "/etc/resolv.conf:/etc/resolv.conf:ro"
      ];
      environment = {
        CRON_SCHEDULE = "0 */6 * * *";
        TZ = config.time.timeZone;
      };
      extraOptions = [ "--network=host" ];
    };

    flaresolverr = {
      image = "ghcr.io/flaresolverr/flaresolverr:v3.5.2";
      environment = {
        LOG_LEVEL = "info";
        TZ = config.time.timeZone;
      };
      ports = [ "${toString ports.flaresolverr}:${toString ports.flaresolverr}" ];
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [
    ports.sonarr
    ports.radarr
    ports.readarr
    ports.prowlarr
    ports.bazarr
    ports.flaresolverr
  ];
}

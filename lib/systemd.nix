# Small helpers for systemd units. Import with:
#   let
#     inherit (import ../lib/systemd.nix) hardened needsData;
#   in
{
  # Standard sandboxing for native services whose NixOS module ships no hardening of its own.
  # Modules that already harden their service (Jellyfin, Bazarr, Nextcloud, Paperless, Immich)
  # don't use this.
  #
  # writablePaths: everything the service needs to write. The rest of the filesystem is read-only.
  #
  #   systemd.services.foo.serviceConfig = hardened [ "/var/lib/foo" ];
  hardened = writablePaths: {
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectHome = true;
    ProtectSystem = "strict";
    ReadWritePaths = writablePaths;
  };

  # For services that use /data (the ZFS pool "tank"). They start only after its datasets are
  # mounted, and don't start at all if mounting failed, so they can't write into an empty /data.
  #
  #   systemd.services.foo = needsData // { serviceConfig = ...; };
  needsData = {
    after = [ "zfs-mount.service" ];
    requires = [ "zfs-mount.service" ];
  };
}

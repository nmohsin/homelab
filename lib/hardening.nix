# Shared systemd sandboxing for native services whose NixOS module ships no hardening of its own.
# Modules that already harden their service (Jellyfin, Bazarr, Nextcloud, Paperless, Immich) don't use this.
#
# Usage in a module:
#   let
#     inherit (import ../lib/hardening.nix) hardened;
#   in
#   {
#     systemd.services.foo.serviceConfig = hardened [ "/var/lib/foo" ];
#   }
{
  # writablePaths: everything the service needs to write. The rest of the filesystem is read-only.
  hardened = writablePaths: {
    NoNewPrivileges = true;
    PrivateTmp = true;
    ProtectHome = true;
    ProtectSystem = "strict";
    ReadWritePaths = writablePaths;
  };
}

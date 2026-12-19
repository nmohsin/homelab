{ pkgs, ports, ... }:
let
  inherit (import ../lib/hardening.nix) hardened;
in
{
  services.stirling-pdf = {
    enable = true;
    # The default build is unfree since 26.11; this one drops built-in login, which we don't use.
    package = pkgs.stirling-pdf-free;
    environment = {
      SERVER_PORT = toString ports.stirlingPdf;
    };
  };

  # No extra writable paths: the module already gives the service its own state directory.
  systemd.services.stirling-pdf.serviceConfig = hardened [ ];

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.stirlingPdf ];
}

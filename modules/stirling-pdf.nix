{ pkgs, ports, ... }:
{
  services.stirling-pdf = {
    enable = true;
    # The default build is unfree since 26.11; this one drops built-in login, which we don't use.
    package = pkgs.stirling-pdf-free;
    environment = {
      SERVER_PORT = toString ports.stirlingPdf;
    };
  };

  systemd.services = {
    stirling-pdf.serviceConfig = {
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectHome = true;
      ProtectSystem = "strict";
    };
  };

  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ ports.stirlingPdf ];
}

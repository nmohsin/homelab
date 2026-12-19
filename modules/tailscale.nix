_: {
  services.tailscale = {
    enable = true;
    openFirewall = true; # Tailscale's WireGuard port (UDP 41641)
  };
}

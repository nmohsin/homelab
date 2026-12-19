{ pkgs, ... }:
{
  # Docker runs every container in this config. Each container is declared in the module for its
  # service via virtualisation.oci-containers, which turns it into a systemd unit (docker-<name>).
  virtualisation = {
    docker = {
      enable = true;
      package = pkgs.docker_29;
    };
    oci-containers.backend = "docker";
  };
}

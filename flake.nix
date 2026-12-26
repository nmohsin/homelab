{
  description = "Homelab NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # 26.05 revision with Sonarr 4.0.20. 26.11 ships a Sonarr 5 prerelease; drop this once 5 is stable.
    nixpkgs-sonarr4.url = "github:NixOS/nixpkgs/5d67bbb77f884d1241d78cc7037efa20762c5294";
    # release-26.11 revision with AudioBookshelf 3.0.1. The nixos-26.11 channel is still on 3.0.0; drop
    # this once `nix flake update` brings 3.0.1 or later.
    nixpkgs-audiobookshelf.url = "github:NixOS/nixpkgs/8789496fa19d9e7a330a97e36691d738fff8d9ef";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixpkgs-sonarr4,
      nixpkgs-audiobookshelf,
      sops-nix,
    }:
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;

      nixosConfigurations.homelab = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          sonarr4 = nixpkgs-sonarr4.legacyPackages.x86_64-linux.sonarr;
          audiobookshelf3 = nixpkgs-audiobookshelf.legacyPackages.x86_64-linux.audiobookshelf;
          # moyfii's Tailscale MagicDNS name, used in links and allowed-host lists.
          tailnetHost = "moyfii.tail083295.ts.net";
          # UID that qBittorrent and RaveBSD run as. Their files on /data belong to it. It is not
          # nadeem's UID (1002); changing it means re-owning those files.
          containerUid = 1000;
          ports = {
            # Media
            jellyfin = 8096;
            seerr = 5055;
            sonarr = 8989;
            radarr = 7878;
            readarr = 8787;
            prowlarr = 9696;
            bazarr = 6767;

            # Books
            ravebsd = 8888;
            audiobookshelf = 13378;
            storyteller = 8001;

            # Downloads
            qbittorrent = 8080;
            mousehole = 5010;
            flaresolverr = 8191;

            # Documents
            paperless = 28981;
            nextcloud = 8085;
            immich = 2283;
            stirlingPdf = 8490;

            # Monitoring (the exporters and cAdvisor are localhost-only)
            homepage = 3000;
            uptimeKuma = 3001;
            prometheus = 9090;
            grafana = 3030;
            nodeExporter = 9100;
            cadvisor = 9800;
            exportarr = {
              sonarr = 9707;
              radarr = 9708;
              prowlarr = 9709;
              bazarr = 9710;
              readarr = 9711;
            };
          };
        };
        modules = [
          sops-nix.nixosModules.sops
          ./hardware-configuration.nix
          ./configuration.nix
        ];
      };
    };
}

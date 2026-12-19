{
  description = "Homelab NixOS configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # 26.05 revision with Sonarr 4.0.20. 26.11 ships a Sonarr 5 prerelease; drop this once 5 is stable.
    nixpkgs-sonarr4.url = "github:NixOS/nixpkgs/5d67bbb77f884d1241d78cc7037efa20762c5294";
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
      sops-nix,
    }:
    {
      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;

      nixosConfigurations.homelab = nixpkgs.lib.nixosSystem {
        system = "x86_64-linux";
        specialArgs = {
          sonarr4 = nixpkgs-sonarr4.legacyPackages.x86_64-linux.sonarr;
          ports = {
            jellyfin = 8096;
            sonarr = 8989;
            radarr = 7878;
            readarr = 8787;
            prowlarr = 9696;
            bazarr = 6767;
            qbittorrent = 8080;
            mousehole = 5010;
            flaresolverr = 8191;
            homepage = 3000;
            uptimekuma = 3001;
            paperless = 28981;
            nextcloud = 8085;
            jellyseerr = 5055;
            prometheus = 9090;
            grafana = 3030;
            nodeExporter = 9100;
            cadvisor = 9800;
            exportarrSonarr = 9707;
            exportarrRadarr = 9708;
            exportarrProwlarr = 9709;
            exportarrBazarr = 9710;
            exportarrReadarr = 9711;
            stirlingPdf = 8490;
            audiobookshelf = 13378;
            ravebsd = 8888;
            storyteller = 8001;
            immich = 2283;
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

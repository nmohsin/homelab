{ pkgs, ... }:
{
  imports = [
    # Base system
    ./modules/users.nix
    ./modules/ssh.nix
    ./modules/packages.nix
    ./modules/secrets.nix
    ./modules/auto-update.nix

    # Storage, network and containers
    ./modules/zfs.nix
    ./modules/networking.nix
    ./modules/tailscale.nix
    ./modules/docker.nix

    # Media and books
    ./modules/jellyfin.nix
    ./modules/arr.nix
    ./modules/audiobookshelf.nix
    ./modules/ravebsd.nix
    ./modules/storyteller.nix

    # Downloads (through ProtonVPN)
    ./modules/downloads.nix

    # Documents
    ./modules/paperless.nix
    ./modules/nextcloud.nix
    ./modules/immich.nix
    ./modules/stirling-pdf.nix

    # Dashboard and monitoring
    ./modules/homepage.nix
    ./modules/monitoring.nix
  ];

  boot = {
    loader.systemd-boot.enable = true;
    loader.efi.canTouchEfiVariables = true;
    kernelPackages = pkgs.linuxPackages;
  };

  hardware.enableRedistributableFirmware = true;

  nix = {
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
    };
  };

  system.stateVersion = "25.11";

  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";

  environment.variables.EDITOR = "vim";
}

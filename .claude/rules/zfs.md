---
paths:
  - "modules/zfs.nix"
  - "configuration.nix"
  - "hardware-configuration.nix"
---

# ZFS and boot

- ZFS needs the LTS kernel (`pkgs.linuxPackages`, not `_latest`). Changing kernel packages needs a reboot.
- `networking.hostId` must match `head -c 8 /etc/machine-id` on moyfii.
- `boot.zfs.extraPools` fails harmlessly on rebuild if the pool doesn't exist yet.
- `services.zfs.autoSnapshot` (7 daily, 4 weekly, 3 monthly; frequent and hourly off) only snapshots
  datasets with `com.sun:auto-snapshot=true`. That is set by hand on `tank`, and
  `tank/downloads` is excluded with `=false`. Neither property is in Nix.
- ZED alerts go to the public ntfy.sh topic `homelab-moyfii-zfs` (`ntfyTopic` in `modules/zfs.nix`).
- Datasets that a service requires (e.g. `tank/immich`) are created by hand before first deploy.
- Services that read or write `/data` order themselves `after = [ "zfs-mount.service" ];`.
  `zfs-import-tank.service` only imports the pool; datasets are mounted afterwards by `zfs-mount`.
  Immich also asserts `/data/immich` is a mount point because it lives on its own dataset.

# File: /etc/nixos/disko.nix
#
{
  disko.devices = {
    disk = {
      # SSD: "main" pool, with the system (impermanent root, /nix, /home and /persistence).
      ssd = {
        device = "/dev/disk/by-id/ata-CT500MX500SSD1_2153E5FA2A8C"; # Crucial MX500 SSD - 500 GB - SATA III
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            # MBR (Master Boot Record) partition for GRUB.
            boot = {
              start = "0M";
              size = "1M";
              type = "EF02";
            };
            # ESP (EFI System Partition) -- Only for UEFI!
            ESP = {
              start = "1M";
              size = "1G";
              type = "EF00";
              content = {
                type = "filesystem";
                format = "vfat";
                mountpoint = "/boot";
                mountOptions = [ "umask=0077" ];
              };
            };
            # ZFS Partition
            zfs = {
              size = "100%";
              content = {
                type = "zfs";
                pool = "main";
              };
            };
          };
        };
      };
      # HDD: "storage" pool, with bulk data mounted on /storage.
      hdd = {
        device = "/dev/disk/by-id/ata-ST500LM012_HN-M500MBB_S2ZYJ9CF302814"; # Samsung ST500LM012 HDD - 500 GB - SATA II
        type = "disk";
        content = {
          type = "gpt";
          partitions = {
            # ZFS Partition
            zfs = {
              size = "100%";
              content = {
                type = "zfs";
                pool = "storage";
              };
            };
          };
        };
      };
    };
    zpool = {
      main = {
        type = "zpool";
        options.ashift = "12"; # 4 KiB sectors (cannot be changed after the pool is created)
        postCreateHook = "zfs list -t snapshot -H -o name | grep -E '^main/root@blank$' || zfs snapshot main/root@blank";
        datasets = {
          root = {
            type = "zfs_fs";
            mountpoint = "/";
            options.mountpoint = "legacy";
            options."com.sun:auto-snapshot" = "false";
          };
          nix = {
            type = "zfs_fs";
            mountpoint = "/nix";
            options.mountpoint = "legacy";
            options."com.sun:auto-snapshot" = "true";
          };
          home = {
            type = "zfs_fs";
            mountpoint = "/home";
            options.mountpoint = "legacy";
            options."com.sun:auto-snapshot" = "true";
          };
          persistence = {
            type = "zfs_fs";
            mountpoint = "/persistence";
            options.mountpoint = "legacy";
            options."com.sun:auto-snapshot" = "true";
          };
        };
      };
      storage = {
        type = "zpool";
        options.ashift = "12"; # 4 KiB sectors (cannot be changed after the pool is created)
        datasets = {
          data = {
            type = "zfs_fs";
            mountpoint = "/storage";
            options.mountpoint = "legacy";
            options."com.sun:auto-snapshot" = "true";
          };
        };
      };
    };
  };
}

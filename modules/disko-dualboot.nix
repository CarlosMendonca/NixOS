{
  config,
  lib,
  ...
}:
let
  cfg = config.hardware.dualbootDisk;
  btrfsMountOptions = [
    "compress=zstd:1"
    "noatime"
  ];
in
{
  options.hardware.dualbootDisk = {
    enable = lib.mkEnableOption "Declarative dual-boot Windows + NixOS Btrfs disk layout via disko";

    device = lib.mkOption {
      type = lib.types.str;
      example = "/dev/disk/by-id/nvme-WD_BLACK_SN770M_2TB_233103400644";
      description = "Persistent /dev/disk/by-id/* path for the shared dual-boot drive.";
    };

    espSize = lib.mkOption {
      type = lib.types.str;
      default = "1G";
      description = "Size of the shared EFI System Partition mounted at /boot.";
    };

    windowsSize = lib.mkOption {
      type = lib.types.str;
      example = "910G";
      description = "Size of the Windows C: partition (half of remaining space after fixed partitions).";
    };

    recoverySize = lib.mkOption {
      type = lib.types.str;
      default = "1G";
      description = "Size of the Windows Recovery partition (Win11 24H2+ recommends >=750 MiB).";
    };

    swapSize = lib.mkOption {
      type = lib.types.str;
      example = "40G";
      description = "Size of the dedicated swap partition (sized to RAM + sqrt(RAM) for hibernation).";
    };

    resumeDevice = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Configure the swap partition as boot.resumeDevice for hibernation.";
    };
  };

  config = lib.mkIf cfg.enable {
    disko.devices.disk.main = {
      type = "disk";
      inherit (cfg) device;
      content = {
        type = "gpt";
        partitions = {
          esp = {
            priority = 1;
            type = "EF00";
            label = "EFI system partition";
            size = cfg.espSize;
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
              extraArgs = [
                "-n"
                "SYSTEM"
              ];
            };
          };

          msr = {
            priority = 2;
            type = "0C01";
            attributes = [ 63 ];
            label = "Microsoft reserved partition";
            size = "16M";
            content = null;
          };

          # Distinct GPT labels avoid /dev/disk/by-partlabel collisions; content = null
          # lets Windows Setup format Windows C: and Recovery cleanly during install.
          windows = {
            priority = 3;
            type = "0700";
            label = "Windows";
            size = cfg.windowsSize;
            content = null;
          };

          recovery = {
            priority = 4;
            type = "2700";
            attributes = [
              0
              63
            ];
            label = "Windows Recovery";
            size = cfg.recoverySize;
            content = null;
          };

          swap = {
            priority = 5;
            type = "8200";
            label = "swap";
            size = cfg.swapSize;
            content = {
              type = "swap";
              extraArgs = [
                "-L"
                "swap"
              ];
              inherit (cfg) resumeDevice;
            };
          };

          # priority defaults to 9001 when size = "100%", filling all remaining space
          nixos = {
            type = "8300";
            label = "nixos";
            size = "100%";
            content = {
              type = "btrfs";
              extraArgs = [
                "-f"
                "-L"
                "nixos"
              ];
              subvolumes = {
                "@" = {
                  mountpoint = "/";
                  mountOptions = btrfsMountOptions;
                };
                "@home" = {
                  mountpoint = "/home";
                  mountOptions = btrfsMountOptions;
                };
                "@nix" = {
                  mountpoint = "/nix";
                  mountOptions = btrfsMountOptions;
                };
                "@log" = {
                  mountpoint = "/var/log";
                  mountOptions = btrfsMountOptions;
                };
                "@snapshots" = {
                  mountpoint = "/.snapshots";
                  mountOptions = btrfsMountOptions;
                };
              };
            };
          };
        };
      };
    };

    # Monthly background scrub checks Btrfs data/metadata checksums on NVMe.
    services.btrfs.autoScrub = {
      enable = true;
      interval = "monthly";
      fileSystems = [ "/" ];
    };

    # Setcap-wrapped Btrfs compression ratio and block layout inspection tools (new in 26.11).
    programs = {
      compsize.enable = true;
      btrfs-heatmap.enable = true;
    };
  };
}

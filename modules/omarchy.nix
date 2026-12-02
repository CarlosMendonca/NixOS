{
  config,
  lib,
  ...
}:
let
  cfg = config.roles.omarchy;
in
{
  options.roles.omarchy = {
    enable = lib.mkEnableOption "Omarchy 4.6-inspired kernel, GPU, and desktop responsiveness tuning";

    kernelTuning.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Apply Omarchy 4.6 desktop VM, THP, NMI watchdog, split-lock, Intel HWP
        dynamic boost, and BBR/FQ client networking defaults.
      '';
    };

    shaderCache.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Raise Mesa and NVIDIA on-disk shader cache ceilings from 1 GiB to 4 GiB
        to reduce shader eviction and recompile stutters across browsers,
        desktop apps, and games.
      '';
    };

    chromeHwVideo.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Pass Chromium hardware video decode/encode feature flags to Google
        Chrome (consumed by users/modules/desktop.nix). Works best on AMD/Intel
        iGPUs; disable on NVIDIA-only hosts unless nvidia-vaapi-driver is
        configured and verified.
      '';
    };

    socketActivatedCups.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Socket-activate CUPS when `services.printing.enable` is true so cupsd
        starts on demand instead of staying resident at boot.
      '';
    };

    ntsync.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Autoload the `ntsync` kernel module so Wine and Proton can use native
        NT synchronization primitives instead of falling back to esync/fsync.
      '';
    };

    nvmeApstCap.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Cap NVMe APST autonomous exit latency at 15 ms (instead of the 100 ms
        kernel default) via udev PM QoS. Keeps idle SSDs in PS3 while avoiding
        50-100 ms PS4 wake stalls (~20-45 mW awake tradeoff; s2idle/D3 sleep
        power is unaffected).
      '';
    };

    wifiPowersave.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Enable NetworkManager Wi-Fi power saving (`wifi.powersave = true`),
        saving ~0.5 W at idle on supported cards such as Intel AX210/AX211.
      '';
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf cfg.kernelTuning.enable {
        boot = {
          # Ensure BBR and FQ modules are loaded before systemd-sysctl runs.
          kernelModules = [
            "sch_fq"
            "tcp_bbr"
          ];

          kernel.sysctl = {
            # Disable NMI hardlockup watchdog to eliminate periodic NMI
            # interrupts (softlockup watchdog stays enabled). Leading "-" lets
            # systemd-sysctl ignore it on kernels without CONFIG_HARDLOCKUP_DETECTOR.
            "-kernel.nmi_watchdog" = 0;

            # Disable x86 split-lock mitigation sleep penalties that hurt games,
            # Wine/Proton, and some JITs.
            "-kernel.split_lock_mitigate" = 0;

            # Avoid periodic kcompactd compaction latency spikes under THP=madvise.
            "vm.compaction_proactiveness" = 0;

            # Collect per-CPU vmstat counters every 10s instead of every 1s on
            # active CPUs to cut timer jitter.
            "vm.stat_interval" = 10;

            # Bound dirty page writeback to 64 MiB / 256 MiB (instead of 10%/20%
            # of RAM) so large writes do not stall the desktop in multi-GiB flushes.
            "vm.dirty_background_bytes" = 67108864;
            "vm.dirty_bytes" = 268435456;
            "vm.dirty_writeback_centisecs" = 1500;

            # BBR + FQ pacing and client-friendly TCP/UDP socket tuning for
            # Wi-Fi, SSH, HTTP/2-3, WebRTC, and Tailscale/WireGuard.
            "net.core.default_qdisc" = "fq";
            "net.ipv4.tcp_congestion_control" = "bbr";
            "net.ipv4.tcp_mtu_probing" = 1;
            "net.ipv4.tcp_slow_start_after_idle" = 0;
            "net.ipv4.tcp_notsent_lowat" = 131072;
            "net.core.rmem_max" = 16777216;
            "net.core.wmem_max" = 16777216;
            "net.ipv4.tcp_wmem" = "4096 16384 16777216";
          };
        };

        systemd.tmpfiles.rules = [
          # Keep THP on madvise and prevent khugepaged from triggering
          # background compaction stalls during MADV_HUGEPAGE scans.
          "w /sys/kernel/mm/transparent_hugepage/enabled - - - - madvise"
          "w /sys/kernel/mm/transparent_hugepage/khugepaged/defrag - - - - 0"
          # Boost Intel HWP frequency on I/O wakeups for snappier bursts under
          # powersave/balanced (silent no-op on AMD or non-HWP CPUs).
          "w /sys/devices/system/cpu/intel_pstate/hwp_dynamic_boost - - - - 1"
        ];
      })

      (lib.mkIf cfg.shaderCache.enable {
        environment.sessionVariables = {
          MESA_SHADER_CACHE_MAX_SIZE = "4G";
          __GL_SHADER_DISK_CACHE_SIZE = "4294967296";
        };
      })

      (lib.mkIf (cfg.socketActivatedCups.enable && config.services.printing.enable) {
        services.printing.startWhenNeeded = true;
      })

      (lib.mkIf cfg.ntsync.enable {
        boot.kernelModules = [ "ntsync" ];
      })

      (lib.mkIf cfg.nvmeApstCap.enable {
        # Only lowers the 100000us kernel default so explicit kernel param
        # overrides (including 0 to disable APST) are preserved.
        services.udev.extraRules = ''
          ACTION=="add|change", SUBSYSTEM=="nvme", KERNEL=="nvme[0-9]*", TEST=="power/pm_qos_latency_tolerance_us", ATTR{power/pm_qos_latency_tolerance_us}=="100000", ATTR{power/pm_qos_latency_tolerance_us}="15000"
        '';
      })

      (lib.mkIf cfg.wifiPowersave.enable {
        networking.networkmanager.wifi.powersave = true;
      })
    ]
  );
}

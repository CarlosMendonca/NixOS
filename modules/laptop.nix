{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.roles.laptop;
  arrCfg = cfg.autoRefreshRate;
in
{
  options.roles.laptop = {
    enable = lib.mkEnableOption "Laptop-specific hardware and power management";

    batteryIdleTimeoutSec = lib.mkOption {
      type = lib.types.int;
      default = 900; # 15min
      description = ''
        Idle duration (in seconds) before GNOME suspends while on battery
        power (see users/modules/desktop.nix). logind has no separate
        battery idle action, so this only affects GNOME's own idle handling
        once a session is running; see `roles.desktop.acIdleTimeoutSec` for
        the AC/pre-login equivalent.
      '';
    };

    hibernateDelaySec = lib.mkOption {
      type = lib.types.int;
      default = 30 * 60; # 30min
      description = ''
        How long (in seconds) the system stays suspended before automatically
        hibernating. Implemented by redirecting systemd's plain `suspend`
        operation to `suspend-then-hibernate`, since GNOME itself has no
        suspend-then-hibernate concept and always requests a plain suspend
        (whether triggered by its idle timer, its Suspend menu item, or
        `systemctl suspend`); this redirect makes every one of those paths
        honor the delay below via `HibernateDelaySec`.
      '';
    };

    autoRefreshRate = {
      enable = lib.mkEnableOption ''
        Automatic refresh-rate switching on AC/battery transitions in GNOME
        Wayland via UPower DBus signals and gnome-randr
      '';

      output = lib.mkOption {
        type = lib.types.str;
        default = "eDP-1";
        description = "Display connector name as reported by `gnome-randr query`.";
      };

      acMode = lib.mkOption {
        type = lib.types.str;
        example = "2560x1600@165.000";
        description = "Display mode ID to apply when on AC power.";
      };

      batteryMode = lib.mkOption {
        type = lib.types.str;
        example = "2560x1600@60.002";
        description = "Display mode ID to apply when on battery power.";
      };
    };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        # Defining a static time zone doesn't work well for laptops that travel
        time.timeZone = lib.mkDefault null;

        environment.systemPackages = [ pkgs.powertop ];

        services.geoclue2 = {
          enable = lib.mkDefault true;
          geoProviderUrl = lib.mkDefault "https://api.beacondb.net/v1/geolocate";
        };

        systemd = {
          sleep.settings.Sleep.HibernateDelaySec = cfg.hibernateDelaySec;
          # Clear upstream ExecStart first; without the leading "", a drop-in
          # appends to Type=oneshot systemd-suspend.service and sleeps twice.
          services.systemd-suspend.serviceConfig.ExecStart = lib.mkForce [
            ""
            "${config.systemd.package}/lib/systemd/systemd-sleep suspend-then-hibernate"
          ];
        };
      }

      (lib.mkIf (arrCfg.enable && config.services.desktopManager.gnome.enable) {
        systemd.user.services.auto-refresh-rate = {
          description = "Switch display refresh rate on AC/battery transitions";
          after = [ "graphical-session.target" ];
          partOf = [ "graphical-session.target" ];
          wantedBy = [ "graphical-session.target" ];

          path = [
            pkgs.coreutils
            pkgs.glib
            pkgs.gnome-randr
          ];

          serviceConfig = {
            Restart = "on-failure";
            RestartSec = 2;
          };

          script = ''
            set -euo pipefail

            OUTPUT=${lib.escapeShellArg arrCfg.output}
            AC_MODE=${lib.escapeShellArg arrCfg.acMode}
            BATTERY_MODE=${lib.escapeShellArg arrCfg.batteryMode}

            apply_for_state() {
              local state="$1"
              local target
              if [[ "$state" == *"<true>"* ]]; then
                target="$BATTERY_MODE"
              elif [[ "$state" == *"<false>"* ]]; then
                target="$AC_MODE"
              else
                return 1
              fi
              gnome-randr modify "$OUTPUT" --mode "$target"
            }

            apply_current() {
              local state
              state="$(gdbus call --system \
                --dest org.freedesktop.UPower \
                --object-path /org/freedesktop/UPower \
                --method org.freedesktop.DBus.Properties.Get \
                org.freedesktop.UPower OnBattery)"
              apply_for_state "$state"
            }

            # Apply on session start (retry briefly while GNOME Shell registers DisplayConfig)
            for _ in 1 2 3 4 5; do
              if apply_current; then
                break
              fi
              sleep 1
            done

            # Watch UPower for AC/battery transitions (event-driven, zero polling)
            gdbus monitor --system \
              --dest org.freedesktop.UPower \
              --object-path /org/freedesktop/UPower |
              while IFS= read -r line; do
                case "$line" in
                  *"'OnBattery': <true>"*)
                    apply_for_state "<true>" || true
                    ;;
                  *"'OnBattery': <false>"*)
                    apply_for_state "<false>" || true
                    ;;
                esac
              done
          '';
        };
      })

      (lib.mkIf config.roles.nvidia.enable {
        # Dynamic Boost shifts the power budget between CPU and NVIDIA GPU on
        # Optimus laptops. On a desktop it has nothing to balance and only spawns
        # a failing nvidia-powerd, so it belongs here rather than in the nvidia module.
        hardware.nvidia.dynamicBoost.enable = lib.mkDefault true;

        # Enable NVIDIA S0ix power management for modern standby (s2idle) laptops.
        boot.kernelParams = [ "nvidia.NVreg_EnableS0ixPowerManagement=1" ];
      })
    ]
  );
}

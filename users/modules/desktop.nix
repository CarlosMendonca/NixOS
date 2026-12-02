{
  osConfig,
  lib,
  pkgs,
  config,
  ...
}:
{
  config = lib.mkIf osConfig.roles.desktop.enable {
    services.easyeffects.enable = true;

    programs = {
      # chromium.enable = true; # using Google Chrome instead
      firefox = {
        enable = true;
        configPath = "${config.xdg.configHome}/mozilla/firefox";
      };
      vscode.enable = true;
    };

    dconf.settings = lib.mkMerge [
      {
        "org/gnome/settings-daemon/plugins/power" = {
          sleep-inactive-ac-timeout = osConfig.roles.desktop.acIdleTimeoutSec;
          sleep-inactive-ac-type = "suspend";
        }
        # Only set a battery timeout on hosts that actually have a battery;
        # leave GNOME's own default alone otherwise.
        // lib.optionalAttrs osConfig.roles.laptop.enable {
          sleep-inactive-battery-timeout = osConfig.roles.laptop.batteryIdleTimeoutSec;
          sleep-inactive-battery-type = "suspend";
        };
      }
      (lib.mkIf osConfig.roles.external-monitor.enable {
        "org/gnome/shell" = {
          disable-user-extensions = false;
          enabled-extensions = [
            pkgs.gnomeExtensions.brightness-control-using-ddcutil.extensionUuid
          ];
        };
      })
      (lib.mkIf osConfig.services.geoclue2.enable {
        "org/gnome/system/location" = {
          enabled = true;
        };
      })
      (lib.mkIf (osConfig.services.geoclue2.enable && osConfig.time.timeZone == null) {
        "org/gnome/desktop/datetime" = {
          automatic-timezone = true;
        };
      })
    ];

    home.packages = [
      # Fonts
      pkgs.nerd-fonts.iosevka
      pkgs.nerd-fonts.iosevka-term

      (
        if osConfig.roles.omarchy.enable && osConfig.roles.omarchy.chromeHwVideo.enable then
          pkgs.google-chrome.override {
            commandLineArgs = [
              # Include WaylandWindowDecorations so this flag list does not
              # clobber the one added by nixpkgs's NIXOS_OZONE_WL wrapper.
              "--enable-features=WaylandWindowDecorations,AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder"
            ];
          }
        else
          pkgs.google-chrome
      )
      # pkgs.pinta # simple photo editor
      pkgs.proton-pass
      pkgs.proton-pass-cli
      pkgs.rustdesk-flutter # consider moving this to system-wide, since it's also a remoting server
      pkgs.spotify-player

      pkgs.wl-clipboard # pkgs.wl-clipboard-rs doesn't work with GNOME
    ];
  };
}

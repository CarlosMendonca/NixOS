{
  config,
  lib,
  ...
}:
let
  verticalResolution = config.hardware.primaryDisplay.verticalResolution;
  wallpaperAvailable = verticalResolution != null;
in
{
  options.users.carlos = {
    enable = lib.mkEnableOption "Carlos' user configuration";
    trusted = lib.mkEnableOption "trusted user for Nix operations";
    canUseGraphics = lib.mkEnableOption "graphics hardware access (adds video group)";
    canUseVirtualization = lib.mkEnableOption "virtualization access (adds libvirtd group)";
    canUseContainers = lib.mkEnableOption "container access (adds podman group)";
    canUseAndroidStudio = lib.mkEnableOption "Android Studio access (adds kvm and adbusers groups)";
  };

  config = lib.mkIf config.users.carlos.enable {
    nix.settings.trusted-users = lib.mkIf config.users.carlos.trusted [ "carlos" ];

    sops.secrets."users/carlos/initial_password_hash" = {
      neededForUsers = true;
    };

    users.users.carlos = {
      isNormalUser = true;
      linger = config.roles.development.enable; # keep user@1000.service (and shpool) alive after SSH logout
      extraGroups = [
        "wheel"
        "networkmanager" # doesn't need to be conditional because we assume every host has networking
      ]
      ++ lib.optionals (config.users.carlos.canUseGraphics && config.roles.desktop.enable) [
        "video"
      ]
      ++ lib.optionals (config.users.carlos.canUseVirtualization && config.roles.virtualization.enable) [
        "libvirtd"
      ]
      ++ lib.optionals (config.users.carlos.canUseContainers && config.roles.containers.enable) [
        "podman"
      ]
      ++
        lib.optionals
          (config.users.carlos.canUseAndroidStudio && config.roles.development.androidStudio.enable)
          [
            "kvm"
            "adbusers"
          ];
      hashedPasswordFile = config.sops.secrets."users/carlos/initial_password_hash".path;

      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHuPS+6cOVy3XmxL/xmec0xSj1JKUmvFeT3OAb0XIH1c"
      ];

      # environment.systemPackages = []; # packages that are exclusive to this user
    };

    home-manager.users.carlos = {
      imports = [
        ./modules
      ];

      home = {
        # Match home-manager stateVersion to system stateVersion
        stateVersion = config.system.stateVersion;

        language = {
          base = "en_US.UTF-8";
          # Switch LC_MEASUREMENT to metric (°C, km, cm) while keeping US English
          # text, currency, dates, and number separators (pt_BR is already in i18n.supportedLocales).
          measurement = "pt_BR.UTF-8";
        };

        file = {
          "Pictures/carlos.jpg".source = ../assets/carlos.jpg; # TODO change to a configuration once it gets implemented; see https://github.com/NixOS/nixpkgs/issues/163080
          "Pictures/headshot_banff_zoom.jpeg".source = ../assets/headshot_banff_zoom.jpeg;
          "Pictures/headshot_banff_zoom_silver.jpeg".source = ../assets/headshot_banff_zoom_silver.jpeg;

          # Wallpapers for secondary displays
          "Pictures/Wallpapers/Rancho_day_1600.png".source = ../assets/Rancho_day_1600.png;
          "Pictures/Wallpapers/Rancho_night_1600.png".source = ../assets/Rancho_night_1600.png;
          "Pictures/Wallpapers/Rancho_day_2160.png".source = ../assets/Rancho_day_2160.png;
          "Pictures/Wallpapers/Rancho_night_2160.png".source = ../assets/Rancho_night_2160.png;

          ".config/ibus/Compose".source = ./dotfiles/ibus-Compose;
        };

        # packages = []; # packages that are exclusive to this user
      };

      # Wallpapers for primary displays
      dconf.settings = lib.mkIf wallpaperAvailable {
        "org/gnome/desktop/background" = {
          picture-uri = "file://${../assets/Rancho_day_${toString verticalResolution}.png}";
          picture-uri-dark = "file://${../assets/Rancho_night_${toString verticalResolution}.png}";
        };

        "org/gnome/desktop/screensaver" = {
          picture-uri = "file://${../assets/Rancho_day_${toString verticalResolution}.png}";
        };
      };

      programs = {
        git.settings.user = {
          name = "Carlos Mendonça";
          email = "CarlosMendonca@users.noreply.github.com";
        };

        bash.shellAliases = {
          pbcopy = "wl-copy";
          pbpaste = "wl-paste";
        };
      };
    };
  };
}

_:
let
  stateVersion = "25.05";
in
{
  imports = [
    ./hardware-configuration.nix
    ../../modules # system roles and functions
    ../../users
  ];

  # Enable roles
  roles = {
    laptop = {
      enable = true;
      batteryIdleTimeoutSec = 15 * 60; # 15min
      hibernateDelaySec = 30 * 60; # 30min
      autoRefreshRate = {
        enable = true;
        output = "eDP-1";
        acMode = "2560x1600@165.000";
        batteryMode = "2560x1600@60.002";
      };
    };

    desktop.acIdleTimeoutSec = 60 * 60; # 1h

    omarchy = {
      enable = true;
      wifiPowersave.enable = true;
    };

    development = {
      enable = true;
      androidStudio.enable = false;
    };
    remoting.enable = true;
    retro-gaming.enable = true;

    containers.enable = true;
    # virtualization.enable = true;
  };

  users.carlos = {
    enable = true;
    trusted = true;
    canUseGraphics = true;

    canUseAndroidStudio = true;
    canUseContainers = true;
    canUseVirtualization = true; # won't matter unless Virtualization role is enabled
  };

  # boot.plymouth.enable = true; # see https://wiki.nixos.org/wiki/Plymouth

  # System-specific settings
  networking.hostName = "X13-NixOS";
  system.stateVersion = stateVersion;

  # System-wide packages specific to this system
  environment.systemPackages = [ ];

  # Dolby Atmos speaker tuning converted from ASUS GV302XI Windows driver
  # (DEV_0294_SUBSYS_10431533) via speaker-tuning-to-easyeffects.
  home-manager.users.carlos.xdg.dataFile = {
    "easyeffects/output" = {
      source = ./easyeffects/output;
      recursive = true;
    };
    "easyeffects/irs" = {
      source = ./easyeffects/irs;
      recursive = true;
    };
    "easyeffects/autoload/output/alsa_output.pci-0000_69_00.6.analog-stereo:Speakers.json".source =
      ./easyeffects/autoload/speakers.json;
  };
}

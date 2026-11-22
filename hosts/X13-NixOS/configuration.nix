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
      hibernateDelaySec = 6 * 60 * 60; # 6h
    };

    desktop.acIdleTimeoutSec = 60 * 60; # 1h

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
}

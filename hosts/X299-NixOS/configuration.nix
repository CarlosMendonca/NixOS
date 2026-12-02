{ config, pkgs-unstable, ... }:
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
    external-monitor.enable = true;

    development.enable = true;
    remoting.enable = true;

    containers.enable = true;
    # virtualization.enable = true;

    # This is a desktop with no battery, so only the AC timeout applies.
    desktop.acIdleTimeoutSec = 2 * 60 * 60; # 2h

    omarchy = {
      enable = true;
      # NVIDIA-only host without nvidia-vaapi-driver; enable separately to test.
      chromeHwVideo.enable = false;
      nvmeApstCap.enable = true;
    };
  };

  # Enable users
  users.carlos = {
    enable = true;
    trusted = true;
    canUseGraphics = true;
    canUseContainers = true;
    canUseVirtualization = true; # won't matter unless Virtualization role is enabled
  };

  # boot.plymouth.enable = true; # see https://wiki.nixos.org/wiki/Plymouth

  hardware.logitech.wireless.enable = true;
  programs.solaar = {
    enable = config.roles.desktop.enable;
    package = pkgs-unstable.solaar;
  };

  # System-specific settings
  networking.hostName = "X299-NixOS";
  networking.interfaces.eno1.wakeOnLan.enable = true; # allow magic packet to wake the machine
  time.timeZone = "America/New_York";
  system.stateVersion = stateVersion;

  # System-wide packages specific to this system
  environment.systemPackages = [ ];
}

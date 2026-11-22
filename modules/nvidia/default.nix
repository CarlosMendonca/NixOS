{ config, lib, ... }:
let
  cfg = config.roles.nvidia;
in
{
  options.roles.nvidia = {
    enable = lib.mkEnableOption "nvidia";
    package = lib.mkOption { type = lib.types.package; };
    powerManagement.finegrained = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    prime = lib.mkOption {
      type = lib.types.attrs;
      default = { };
    };
  };

  config = lib.mkIf cfg.enable {
    hardware.nvidia = {
      inherit (cfg) package prime;
      modesetting.enable = true;
      nvidiaSettings = true;
      open = true;
      powerManagement.enable = true;
      powerManagement.finegrained = cfg.powerManagement.finegrained;
    };
    services.xserver.videoDrivers = [ "nvidia" ];
  };
}

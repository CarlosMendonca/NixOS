{ pkgs, ... }:
let
  kernelPackages = pkgs.linuxPackages_latest;
  nvidiaDriver620_85_02 = import ../../modules/nvidia/620_85_02.nix kernelPackages;
in
{
  imports = [
  ];

  boot = {
    blacklistedKernelModules = [ "nouveau" ];

    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "ahci"
        "nvme"
        "usbhid"
        "usb_storage"
        "sd_mod"
      ];

      kernelModules = [ ];
    };

    kernelModules = [
      "kvm-intel"
    ];

    inherit kernelPackages;

    kernelParams = [ ];

    loader = {
      systemd-boot.enable = true;
      systemd-boot.configurationLimit = 5;
      efi.canTouchEfiVariables = true;
    };

    resumeDevice = "/dev/disk/by-label/swap";
  };

  hardware = {
    primaryDisplay.verticalResolution = 2160;

    cpu.intel.updateMicrocode = true;
    enableAllFirmware = true;

    graphics = {
      enable = true;
      enable32Bit = true;
    };
  };

  roles.nvidia = {
    enable = true;
    package = nvidiaDriver620_85_02;
  };

  services = {
    fstrim.enable = true;
    tlp.enable = false;
  };

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/SYSTEM";
    fsType = "vfat";
  };

  swapDevices = [ { device = "/dev/disk/by-label/swap"; } ];

  #specialisation.experimental.configuration = {
  #  boot.kernelPackages  = lib.mkForce pkgs.linuxPackages_7_0;
  #  roles.nvidia.package = lib.mkForce (import ../../modules/nvidia/590_44_01.nix pkgs.linuxPackages_7_0);
  #};
}

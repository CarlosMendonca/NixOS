{ pkgs, ... }:
let
  nvidiaDriver620_73_04_kernel7_3 = import ../../modules/nvidia/620_73_04.nix pkgs.linuxPackages_7_3;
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

    kernelPackages = pkgs.linuxPackages_7_3;

    kernelParams = [ ];

    loader = {
      systemd-boot.enable = true;
      systemd-boot.configurationLimit = 5;
      efi.canTouchEfiVariables = true;
    };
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
    package = nvidiaDriver620_73_04_kernel7_3;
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

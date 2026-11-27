{ lib, pkgs, ... }:
let
  nvidiaDriver620_73_04_kernel7_3 = import ../../modules/nvidia/620_73_04.nix pkgs.linuxPackages_7_3;
in
{
  imports = [
  ];

  boot = {
    blacklistedKernelModules = [
      # "k10temp" # AMD temperature sensor?
      "nouveau"
    ];

    # extraModulePackages = [ config.boot.kernelPackages.zenpower ];

    initrd.availableKernelModules = [
      "nvme"
      "xhci_pci"
      "thunderbolt"
      "usbhid"
      "usb_storage"
      "sd_mod"
      "sdhci_pci"
    ];

    kernelModules = [
      "kvm-amd"
      # "zenpower"
    ];

    kernelPackages = pkgs.linuxPackages_7_3;

    kernelParams = [
      # "mem_sleep_default=deep"
      # "pcie_aspm.policy=powersupersave"
      "amdgpu.sg_display=0"
      "amdgpu.dcdebugmask=0x10"
      "amdgpu.gpu_recovery=1"
      "amd_pstate=active"
    ];

    loader = {
      systemd-boot.enable = true;
      systemd-boot.configurationLimit = 20;
      efi.canTouchEfiVariables = true;
    };

    resumeDevice = "/dev/disk/by-label/swap";
  };

  hardware = {
    primaryDisplay.verticalResolution = 1600;

    amdgpu.initrd.enable = true;
    cpu.amd.updateMicrocode = true;
    enableAllFirmware = true;

    graphics = {
      enable = true;
      enable32Bit = true;
    };

    sensor.iio.enable = true;

    # ASUS SBIOS disables nvidia-powerd's Dynamic Boost DC controller and triggers
    # repeated NVRM PlatformRequestHandler assertions while competing with asusd.
    nvidia.dynamicBoost.enable = false;
  };

  services = {
    asusd.enable = true;
    supergfxd.enable = true;

    fstrim.enable = true;

    tlp.enable = false; # deferring to power-profiles-daemon / asusd

    udev.extraHwdb = ''
      evdev:name:*:dmi:bvn*:bvr*:bd*:svnASUS*:pn*:*
      KEYBOARD_KEY_ff31007c=f20
    '';
  };

  # systemd.targets = {
  #   hibernate.enable              = false;
  #   hybrid-sleep.enable           = false;
  #   suspend-then-hibernate.enable = false;
  # }; # re-enabled hibernation; keeping this here in case it needs to be disabled again

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/SYSTEM";
    fsType = "vfat";
  };

  swapDevices = [ { device = "/dev/disk/by-label/swap"; } ];

  roles.nvidia = {
    enable = true;
    package = nvidiaDriver620_73_04_kernel7_3;
    powerManagement.finegrained = true;
    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
      amdgpuBusId = "PCI:69:0:0";
      nvidiaBusId = "PCI:1:0:0";
    };
  };

  specialisation.no-dGPU.configuration = {
    roles.nvidia.enable = lib.mkForce false;
  };
}

{ pkgs, ... }:
let
  kernelPackages = pkgs.linuxPackages_latest;
  nvidiaDriver620_85_02 = import ../../modules/nvidia/620_85_02.nix kernelPackages;
in
{
  imports = [
  ];

  boot = {
    blacklistedKernelModules = [
      # "k10temp" # AMD temperature sensor?
      "nouveau"
    ];

    # Out-of-tree drm_panel_backlight_quirks override for X13 min_brightness=1.
    # Easy to revert: remove this entry and hosts/X13-NixOS/panel-backlight-quirk.nix.
    extraModulePackages = [
      (pkgs.callPackage ./panel-backlight-quirk.nix {
        inherit (kernelPackages) kernel;
      })
    ];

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

    inherit kernelPackages;

    kernelParams = [
      # "mem_sleep_default=deep"
      # "pcie_aspm.policy=powersupersave"
      "acpi_backlight=native" # use amdgpu_bl instead of nvidia_wmi_ec_backlight (breaks when dgpu_disable=1)
      # Allow Scatter/Gather (S/G) display scanout from system RAM instead of pinning framebuffers in the 512 MiB iGPU VRAM carve-out.
      # Revert: uncomment `"amdgpu.sg_display=0"` if the display shows white/corrupted screens on wake or external monitor attach.
      # "amdgpu.sg_display=0"
      # AMD Panel Self Refresh (PSR) re-enabled on kernel 7.3+ to save ~0.5-1 W at idle.
      # Revert: uncomment `"amdgpu.dcdebugmask=0x10"` if the display flickers, stutters, or freezes on static screens.
      # "amdgpu.dcdebugmask=0x10"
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

  # Re-probe hid_asus on resume: after S4 hibernation the USB root hub loses power
  # and resets the ASUS N-KEY MCU (0b05:19b6), and hid-asus's reset_resume does not
  # re-run the full probe MCU init + backlight restore sequence.
  powerManagement.resumeCommands = ''
    ${pkgs.kmod}/bin/modprobe -r hid_asus && ${pkgs.kmod}/bin/modprobe hid_asus || true
  '';

  # Enable Intel AX210 (iwlmvm) Wi-Fi power saving (~0.5 W idle savings).
  # Revert: remove this line (or set to false) if Wi-Fi drops connections or shows latency spikes.
  networking.networkmanager.wifi.powersave = true;

  services = {
    asusd.enable = true;
    supergfxd = {
      enable = true;
      settings = {
        mode = "Integrated";
        vfio_enable = false;
        vfio_save = false;
        always_reboot = false;
        no_logind = false;
        logout_timeout_s = 180;
        # Use ASUS ACPI dgpu_disable so Integrated mode cuts hardware power to the
        # RTX 4070 instead of leaving it unbound and active after suspend/resume.
        hotplug_type = "Asus";
      };
    };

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
    package = nvidiaDriver620_85_02;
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

  # Redundant now that supergfxd defaults to Integrated + hotplug_type = "Asus"
  # (dgpu_disable=1 cuts dGPU power to 0 W), and doubles initrd usage on /boot.
  # Re-add `lib` to the module args above if re-enabling.
  # specialisation.no-dGPU.configuration = {
  #   roles.nvidia.enable = lib.mkForce false;
  # };
}

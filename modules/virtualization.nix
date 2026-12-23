{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.roles.virtualization = {
    enable = lib.mkEnableOption "Virtualization role configuration for QEMU/KVM virtualization";
  };

  config = lib.mkIf config.roles.virtualization.enable {
    # Virtualization role requires desktop role
    roles.desktop.enable = lib.mkDefault true;

    # Target the system daemon by default for virsh / virt-install / scripts
    environment.sessionVariables.LIBVIRT_DEFAULT_URI = "qemu:///system";

    # Enable libvirt for virtualization
    virtualisation.libvirtd = {
      enable = true;
      onBoot = "ignore";
      onShutdown = "shutdown";
      nss = {
        enable = true;
        enableGuest = true;
      };
      qemu = {
        package = pkgs.qemu_kvm; # instead of pkgs.qemu_full, which would include other architectures which we don't need
        runAsRoot = false;
        swtpm.enable = true;
        vhostUserPackages = [ pkgs.virtiofsd ];
      };
    };

    # Allow members of libvirtd to create/manage VM images directly in /var/lib/libvirt/images
    systemd.tmpfiles.rules = [
      "d /var/lib/libvirt/images 2775 root libvirtd -"
    ];

    # Ensure the default NAT network (virbr0) is autostarted and active without manual virsh steps
    systemd.services.libvirtd-default-network = {
      description = "Ensure libvirt default NAT network is autostarted and active";
      after = [ "libvirtd.service" ];
      requires = [ "libvirtd.service" ];
      wantedBy = [ "multi-user.target" ];
      path = [
        config.virtualisation.libvirtd.package
        pkgs.gnugrep
      ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        virsh net-autostart default
        if ! virsh net-list --name | grep -qx default; then
          virsh net-start default
        fi
      '';
    };

    # Enable spice USB redirection
    virtualisation.spiceUSBRedirection.enable = true;

    programs.virt-manager.enable = true;
  };
}

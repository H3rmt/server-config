{
  lib,
  modulesPath,
  ...
}:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  boot = {
    kernel.sysctl = {
      "net.ipv4.ip_forward" = 1;
      "net.ipv6.conf.all.forwarding" = 1;
      "net.core.rmem_max" = 7500000;
      "net.core.wmem_max" = 7500000;
    };
    # SeaBIOS needs GRUB here; systemd-boot only works with UEFI.
    loader.grub = {
      enable = true;
      efiSupport = false;
      device = "/dev/sda";
    };
    loader.timeout = 15;

    # No host-specific always-on kernel modules needed.
    supportedFilesystems = [ "nfs" ];
    kernelModules = [
      "iscsi_tcp"
    ];
    kernelParams = [
      "boot.shell_on_fail"
      "hugepagesz=2M"
      "hugepages=1024"
    ];
    # Minimal storage/virtualization modules required early during boot.
    initrd.availableKernelModules = [
      "ahci"
      "xhci_pci"
      "virtio_pci"
      "virtio_scsi"
      "sd_mod"
      "sr_mod"
    ];

    # No extra early-boot modules needed.
    initrd.kernelModules = [ ];

    # Run ARM containers/builds via binfmt on x86_64.
    binfmt.emulatedSystems = [
      "aarch64-linux"
      "armv7l-linux"
    ];
  };

  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXROOT";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/NIXBOOT";
    fsType = "ext4";
  };

  swapDevices = [ ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}

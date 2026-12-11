{
  lib,
  config,
  pkgs,
  ...
}:
{
  boot = {
    kernel.sysctl = {
      "net.ipv4.ip_forward" = 1;
      "net.ipv6.conf.all.forwarding" = 1;
      "net.ipv6.conf.all.accept_ra" = 2;
      "net.ipv6.conf.all.accept_ra_rt_info_max_plen" = 64;
      "net.core.rmem_max" = 7500000;
      "net.core.wmem_max" = 7500000;
    };
    # UEFI boot setup for this host.
    loader.systemd-boot = {
      enable = true;
    };
    loader.timeout = 15;

    loader.efi.canTouchEfiVariables = true;
    zfs.forceImportRoot = false;
    zfs.extraPools = [ "tank" ];

    # Keep explicit because this host mounts ZFS datasets.
    supportedFilesystems = [
      "zfs"
      "nfs"
    ];
    kernelModules = [
      "iscsi_tcp"
    ];
    kernelParams = [
      "boot.shell_on_fail"
      "nvme_core.multipath=Y"
      "hugepagesz=2M"
      "hugepages=1024"
    ];

    # Minimal storage/USB modules required early during boot.
    initrd.availableKernelModules = [
      "ahci"
      "xhci_pci"
      "usbhid"
      "usb_storage"
      "sd_mod"
    ];

    # No extra early-boot modules needed.
    initrd.kernelModules = [ ];

    # Run ARM containers/builds via binfmt on x86_64.
    binfmt.emulatedSystems = [
      "aarch64-linux"
      "armv7l-linux"
    ];
  };

  hardware.cpu.intel.updateMicrocode = true;

  fileSystems."/" = {
    device = "/dev/disk/by-label/NIXROOT";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/NIXBOOT";
    fsType = "vfat";
    options = [
      "fmask=0022"
      "dmask=0022"
    ];
  };
  fileSystems."/mnt/tank-longhorn" = {
    device = "/dev/zvol/tank/longhorn";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.device-timeout=45s"
    ];
  };

  swapDevices = [
    {
      device = "/.swapfile";
      size = 8 * 1024; # 8GB
    }
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}

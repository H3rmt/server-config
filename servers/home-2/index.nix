{
  lib,
  config,
  pkgs,
  ...
}:
let
  btopConfig = pkgs.writeText "btop.conf" ''
    show_gpu_info = "On"
    shown_gpus = "nvidia"
    shown_boxes = "cpu mem net proc gpu0"
    update_ms = 500
    save_config_on_exit = false
  '';
in
{
  imports = [
    ./net.nix
    ./host.nix
    ./secrets.nix
  ];

  networking.nftables.enable = true;
  networking.hostName = "home-2";
  networking.hostId = "7d4d5121";
  networking.firewall = {
    enable = true;
    rejectPackets = true;
    interfaces."home-uplink" = {
      allowedTCPPorts = [ ];
      allowedUDPPorts = [
        51820 # k3s, flannel-wg: accept the OVH peer over the host's global IPv6
        5353 # mDNS
        9522 # SMA Speedwire
      ];
    };
    trustedInterfaces = [
      "cni0"
      "flannel-wg"
      # "flannel-wg-v6" # IPv6 cluster networking disabled
      "wpan0"
    ];
  };

  services.fail2ban.enable = lib.mkForce false;
  services.zfs.autoScrub.enable = true;

  users.users.btop = {
    isNormalUser = true;
    description = "btop console display";
    hashedPassword = "!";
    shell =
      (pkgs.writeShellScriptBin "btop-login" "exec ${pkgs.btop-cuda}/bin/btop --config ${btopConfig}")
      // {
        shellPath = "/bin/btop-login";
      };
  };
  services.getty.autologinUser = "btop";

  services.k3s = {
    enable = true;
    tokenFile = config.sops.secrets.k3s-token.path;
    role = "agent";
    nodeName = "${config.networking.hostName}.${config.networking.domain}";
    nodeLabel = [
      "nvidia.com/gpu.present=true"
      "thread-usb=1"
      "location=home"
      "entrance=false"
      "size=large"
    ];
    clusterInit = false;
    serverAddr = "https://k3s.h3rmt.dev:6443";
    extraFlags = [ "--node-external-ip=2a02:810d:2c04:8600:329c:23ff:fece:db65" ];
  };

  systemd.services.k3s.unitConfig.RequiresMountsFor = "/mnt/tank-longhorn";

  hardware.bluetooth.enable = true;

  # NVIDIA
  services.xserver = {
    enable = false;
    videoDrivers = [ "nvidia" ];
  };
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    open = false;
    nvidiaSettings = true;
    powerManagement.enable = false;
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
    nvidiaPersistenced = true;
  };
  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia-container-toolkit.mount-nvidia-executables = true;

  virtualisation.docker.enableNvidia = true;
  services.k3s.containerdConfigTemplateV3 = ''
    {{ template "base" . }}

    [plugins."io.containerd.cri.v1.runtime".containerd.runtimes.nvidia]
      privileged_without_host_devices = false
      runtime_type = "io.containerd.runc.v2"

    [plugins."io.containerd.cri.v1.runtime".containerd.runtimes.nvidia.options]
      BinaryName = "${pkgs.nvidia-container-toolkit.tools}/bin/nvidia-container-runtime.cdi"
  '';
}

{
  lib,
  config,
  pkgs,
  ...
}:
{
  imports = [
    ./net.nix
    ./host.nix
  ];

  networking.nftables.enable = true;
  networking.hostName = "hetzner-1";
  networking.firewall = {
    enable = true;
    rejectPackets = true;
    interfaces."eth0" = {
      allowedTCPPorts = [
        80 # Traefik HTTP
        443 # Traefik HTTPS/WebSocket
        6443 # k3s: required so that pods can reach the API server (running on port 6443 by default)
        2379 # k3s, etcd clients: required if using a "High Availability Embedded etcd" configuration
        2380 # k3s, etcd peers: required if using a "High Availability Embedded etcd" configuration
      ];
      allowedUDPPorts = [
        443 # Traefik HTTP/3
        51820 # k3s, flannel-wg (wireguard-native): required so NATed nodes (home-2) can establish the tunnel
        # 51821 # k3s, flannel-wg-v6 (IPv6 cluster networking disabled)
        8472 # k3s, flannel: required if using multi-node for inter-node networking
      ];
    };
    trustedInterfaces = [
      "cni0"
      "flannel-wg"
      # "flannel-wg-v6" # IPv6 cluster networking disabled
    ];
  };

  services.fail2ban.enable = lib.mkForce false;

  services.k3s = {
    enable = true;
    tokenFile = config.sops.secrets.k3s-token.path;
    role = "server";
    nodeName = "${config.networking.hostName}.${config.networking.domain}";
    nodeLabel = [
      "location=germany"
      "size=small"
      "entrance=true"
    ];
    clusterInit = false;
    serverAddr = "https://k3s.h3rmt.dev:6443";
    extraFlags = [
      "--flannel-backend=wireguard-native"
      "--flannel-external-ip"
      "--disable=traefik"
      # IPv6 pod/service networking is disabled; host-level IPv6 remains enabled.
      # "--flannel-ipv6-masq"
      # "--cluster-cidr=10.42.0.0/16,fd42:42::/56"
      # "--service-cidr=10.43.0.0/16,fd42:43::/112"
      "--cluster-cidr=10.42.0.0/16"
      "--service-cidr=10.43.0.0/16"
      "--tls-san=k3s.h3rmt.dev"
      "--node-external-ip=${config.custom.server."hetzner-1".public-ip-v4},${
        config.custom.server."hetzner-1".public-ip-v6
      }"
      "--kube-controller-manager-arg=node-eviction-rate=0.5"
    ];
  };
}

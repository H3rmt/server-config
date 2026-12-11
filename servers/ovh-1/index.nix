{
  config,
  ...
}:
{
  imports = [
    ./net.nix
    ./host.nix
    ./vms.nix
  ];

  networking.nftables.enable = true;
  networking.hostName = "ovh-1";
  networking.firewall = {
    enable = true;
    rejectPackets = true;
    interfaces = {
      eth0 = {
        allowedTCPPorts = [
          80 # Traefik HTTP
          443 # Traefik HTTPS
          6443 # k3s: required so that pods can reach the API server (running on port 6443 by default)
          2379 # k3s, etcd clients: required if using a "High Availability Embedded etcd" configuration
          2380 # k3s, etcd peers: required if using a "High Availability Embedded etcd" configuration

          222 # temp ssh access
          25565 # minecraft access
          8443 # incus webui
          8100 # minecraft webui
        ];
        allowedUDPPorts = [
          443 # Traefik HTTP/3
          51820 # k3s, flannel-wg (wireguard-native): required so NATed nodes (home-2) can establish the tunnel
          # 51821 # k3s, flannel-wg-v6 (IPv6 cluster networking disabled)
          8472 # k3s, flannel: required if using multi-node for inter-node networking

          25565 # minecraft voice mod access
        ];
      };
      incusbr0 = {
        allowedTCPPorts = [
          53
          67
        ];
        allowedUDPPorts = [
          53
          67
        ];
      };
    };
    trustedInterfaces = [
      "cni0"
      "flannel-wg"
      # "flannel-wg-v6" # IPv6 cluster networking disabled
    ];
  };

  virtualisation.incus = {
    enable = true;
    ui.enable = true;
    preseed = {
      config = {
        "core.https_address" = "37.187.250.146:8443";
      };
    };
  };

  services.k3s = {
    enable = true;
    tokenFile = config.sops.secrets.k3s-token.path;
    role = "server";
    nodeName = "${config.networking.hostName}.${config.networking.domain}";
    nodeLabel = [
      "location=france"
      "size=large"
      "entrance=true"
    ];
    # Note: This must be true the very first time the cluster is initialized, but must be set to false for subsequent runs.
    clusterInit = false;
    # Might need to be disabled on very first time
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
      "--node-external-ip=${config.custom.server."ovh-1".public-ip-v4},${
        config.custom.server."ovh-1".public-ip-v6
      }"
      "--kube-controller-manager-arg=node-eviction-rate=0.5"
    ];
  };

  # disable raid alerting via mail
  systemd.services.mdmonitor.enable = false;
}

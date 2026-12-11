{
  config,
  ...
}:
{
  imports = [
    ./net.nix
    ./host.nix
  ];

  networking.nftables.enable = true;
  networking.hostName = "racknerd-1";
  networking.firewall = {
    enable = true;
    rejectPackets = true;
    interfaces.eth0.allowedUDPPorts = [
      51820 # k3s flannel WireGuard
      # 51821 # k3s flannel IPv6 WireGuard (IPv6 cluster networking disabled)
    ];
    trustedInterfaces = [
      "cni0"
      "flannel-wg"
      # "flannel-wg-v6" # IPv6 cluster networking disabled
    ];
  };

  services.k3s = {
    enable = true;
    tokenFile = config.sops.secrets.k3s-token.path;
    role = "agent";
    nodeName = "${config.networking.hostName}.${config.networking.domain}";
    nodeLabel = [
      "location=new-york"
      "size=micro"
      "entrance=false"
    ];
    clusterInit = false;
    serverAddr = "https://k3s.h3rmt.dev:6443";
  };
}

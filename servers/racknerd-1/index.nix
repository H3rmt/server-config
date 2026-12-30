{
  config,
  ...
}:
{
  imports = [
    ./net.nix
    ./host.nix
    ./secrets.nix
  ];

  networking.nftables.enable = true;
  networking.hostName = "racknerd-1";
  networking.firewall = {
    enable = true;
    rejectPackets = true;
    interfaces."main-uplink".allowedTCPPorts = [
      8000 # Tor bridge pluggable transport
      9001 # Tor relay ORPort
    ];
    trustedInterfaces = [
      "cni0"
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
    extraFlags = [
      "--flannel-iface=wg-mesh"
      "--node-ip=${config.custom.server."racknerd-1".wireguard-mesh-ip},${
        config.custom.server."racknerd-1".wireguard-mesh-ipv6
      }"
      "--node-external-ip=${config.custom.server."racknerd-1".public-ip-v4}"
    ];
  };
}

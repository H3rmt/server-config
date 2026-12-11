{
  config,
  ...
}:
{
  imports = [
    ./net.nix
    ./host.nix
    ./secrets.nix
    ../wireguard-mesh.nix
  ];

  networking.nftables.enable = true;
  networking.hostName = "racknerd-1";
  networking.firewall = {
    enable = true;
    rejectPackets = true;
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
    serverAddr = "https://${config.custom.server."hetzner-1".wireguard-mesh-ip}:6443";
    extraFlags = [
      "--flannel-iface=wg-mesh"
      "--node-ip=${config.custom.server."racknerd-1".wireguard-mesh-ip}"
      "--node-external-ip=${config.custom.server."racknerd-1".public-ip-v4}"
    ];
  };
}

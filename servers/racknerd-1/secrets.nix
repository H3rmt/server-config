{ ... }:
{
  sops.secrets.wireguard-mesh-private = {
    sopsFile = ./secrets/wireguard-mesh.enc.yaml;
    key = "private-key";
    owner = "systemd-network";
    group = "systemd-network";
    mode = "0400";
  };
}

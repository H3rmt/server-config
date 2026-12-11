{ ... }:
{
  sops.secrets.wireguard-mesh-private = {
    sopsFile = ./secrets/wireguard-mesh.enc.yaml;
    key = "private-key";
  };
}

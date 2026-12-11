{ ... }:
{
  sops.secrets.zfs-key = {
    sopsFile = ./secrets/nixos.enc.yaml;
    key = "zfs-key";
  };
  sops.secrets.wireguard-mesh-private = {
    sopsFile = ./secrets/wireguard-mesh.enc.yaml;
    key = "private-key";
  };
}

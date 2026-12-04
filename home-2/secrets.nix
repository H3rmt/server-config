{ ... }:
{
  sops.secrets.zfs-key = {
    sopsFile = ./secrets/nixos.yaml;
    key = "zfs-key";
  };
}

{ ... }:
{
  sops.secrets.zfs-key = {
    sopsFile = ./secrets/nixos.enc.yaml;
    key = "zfs-key";
  };
}

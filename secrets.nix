{ ... }:
{
  # on remote machine
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  # on dev machine
  sops.age.keyFile = "./age.key";

  sops.secrets.k3s-token = {
    key = "k3s-token";
    sopsFile = ./secrets/nixos.enc.yaml;
  };
  sops.secrets.root-pass = {
    key = "root-pass";
    neededForUsers = true;
    sopsFile = ./secrets/nixos.enc.yaml;
  };
}

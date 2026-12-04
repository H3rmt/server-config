{ ... }:
{
  sops.defaultSopsFile = ./secrets/nixos.yaml;
  # on remote machine
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
  # on dev machine
  sops.age.keyFile = "./age.key";

  sops.secrets.k3s-token = {
    key = "k3s-token";
  };

  sops.secrets.root-pass = {
    key = "root-pass";
    neededForUsers = true;
  };
}

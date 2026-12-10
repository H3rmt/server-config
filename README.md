## Install:

```bash
# update boot.* in host.nix
# update ips, macs, etc in net.nix
# values from /etc/nixos

# get new age key from sshkey
ssh-keygen -y -f /etc/ssh/ssh_host_ed25519_key | nix --extra-experimental-features 'nix-command flakes' run nixpkgs#ssh-to-age --
# add value to /.sops.yaml

# check nix channel
nix-channel --list
nix-channel --remove nixos
nix-channel --add https://nixos.org/channels/nixos-unstable nixos
nix-channel --update -v

nix-shell -p git micro htop tmux

git clone https://github.com/H3rmt/server-config.git /root/server-config

# adjust hostname
hostname racknerd-1 # (use hostname here)
# try build
nixos-rebuild build --flake '/root/server-config/servers#'
# remove old files to prevent accidental build
mv /etc/nixos /etc/nixos-old
```

## NixOS secrets

SOPS-Nix decrypts NixOS secrets at activation using each host's SSH host key.
The NixOS secret files are encrypted for their target hosts and an external admin age identity at `./age.key`.

## Add a server

After the new server has its SSH host key, derive its public age recipient on
that server:

```sh

```

Copy only the resulting `age1...` public value and add it to the rules in `.sops.yaml`. Then rerun the raw.yaml files

On the admin machine, update the shared encrypted file's recipients:

```sh
SOPS_AGE_KEY_FILE="./age.key" sops updatekeys --yes secrets/nixos.yaml
```

Commit the updated encrypted file and the new host configuration. The server's
existing `sops.age.sshKeyPaths` setting uses its `/etc/ssh/ssh_host_ed25519_key`
private key to decrypt the file during activation.

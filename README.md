## Install: 
```
# adjust networking and copy generated hardware config from /etc/nixos

# check nix channel
nix-channel --list
nix-channel --remove nixos
nix-channel --add https://nixos.org/channels/nixos-unstable nixos
nix-channel --update

nix-shell -p git nix-output-monitor micro htop tmux

mv /etc/nixos /etc/nixos-old
git clone git@github.com:H3rmt/server-config.git /etc/nixos

# update boot.* in host.nix

# update ips, macs, etc in net.nix

# edit the ignored *.raw.yaml files, then execute them from the repo root
./secrets/nixos.raw.yaml
./home-2/secrets/nixos.raw.yaml

nixos-rebuild switch --flake '.#' |& nom
```

## NixOS secrets

SOPS-Nix decrypts NixOS secrets at activation using each host's SSH host key.
The NixOS secret files are encrypted for their target hosts and an external
admin age identity at `~/.config/sops/age/server-config.txt`. Keep that private
key out of Git and back it up securely. The Flux SOPS key remains separate.
The executable `*.raw.yaml` files are ignored by Git; they encrypt their own
contents to the corresponding `*.yaml` SOPS files. `root-pass` must contain a
password hash, not a plaintext password.

## Add a server

After the new server has its SSH host key, derive its public age recipient on
that server:

```sh
ssh-keygen -y -f /etc/ssh/ssh_host_ed25519_key |
  nix run nixpkgs#ssh-to-age --
```

Copy only the resulting `age1...` public value—not the SSH private key—and add
it to the `secrets/nixos.yaml` recipient rule in `.sops.yaml`. This shared file
contains both the k3s token and root password hash. Do not add the new server to
the home-2 ZFS-secret rule unless it also needs that key.

On the admin machine, update the shared encrypted file's recipients:

```sh
SOPS_AGE_KEY_FILE="$HOME/.config/sops/age/server-config.txt" \
  sops updatekeys --yes secrets/nixos.yaml
```

Commit the updated encrypted file and the new host configuration. The server's
existing `sops.age.sshKeyPaths` setting uses its `/etc/ssh/ssh_host_ed25519_key`
private key to decrypt the file during activation.

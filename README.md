## Install:

```bash
# update boot.* in host.nix
# update ips, macs, etc in net.nix
# values from /etc/nixos

# get new age key from sshkey
ssh-keygen -y -f /etc/ssh/ssh_host_ed25519_key | nix --extra-experimental-features 'nix-command flakes' run nixpkgs#ssh-to-age --
# add value to /.sops.yaml, reexecute any secrets as needed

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

## Tmux SSH workspaces

`tmux-workspace SESSION_NAME` attaches to an existing named session or creates
the default workspace on first connection. The first window starts in
`~/server-config` with an 80/20 left/right split; the right pane runs
`watch -n 15 wg`. Windows 2 and 3 run `btop` and `htop`, and window 4 is a root
shell in `/root`.

Use it as an SSH remote command and choose a session name in `~/.ssh/config`:

```sshconfig
Host server.tmux
    HostName server.example.net
    RequestTTY yes
    RemoteCommand tmux-workspace server
```

Then connect with `ssh server.tmux`. The helper is installed by the NixOS
configuration; rebuild the target before using it.

## NixOS pre-commit build check

The pre-commit hook builds all NixOS configurations before allowing a commit.
Enable the repository hook once with:

```sh
git config --local core.hooksPath .githooks
```

You can also run the check directly with `./scripts/check-nixos-builds.sh`.

## NixOS secrets

SOPS-Nix decrypts NixOS secrets at activation using each host's SSH host key.
The NixOS secret files are encrypted for their target hosts and an external admin age identity at `./age.key`.

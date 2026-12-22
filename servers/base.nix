{
  config,
  pkgs,
  lib,
  ...
}:
let
  zfsCompatibleKernelPackages = lib.filterAttrs (
    name: kernelPackages:
    (builtins.match "linux_[0-9]+_[0-9]+" name) != null
    && (builtins.tryEval kernelPackages).success
    && (!kernelPackages.${config.boot.zfs.package.kernelModuleAttribute}.meta.broken)
  ) pkgs.linuxKernel.packages;
  latestKernelPackage = lib.last (
    lib.sort (a: b: (lib.versionOlder a.kernel.version b.kernel.version)) (
      builtins.attrValues zfsCompatibleKernelPackages
    )
  );
  tmuxWorkspace = pkgs.writeShellApplication {
    name = "tmux-workspace";
    runtimeInputs = [ pkgs.tmux ];
    text = ''
      if [[ $# -ne 1 || ! "$1" =~ ^[A-Za-z0-9_.-]+$ ]]; then
        echo "Usage: tmux-workspace SESSION_NAME" >&2
        exit 2
      fi

      session_name="$1"
      project_dir="$HOME/server-config"

      if ! tmux has-session -t "=$session_name" 2>/dev/null; then
        if [[ ! -d "$project_dir" ]]; then
          echo "Expected project directory does not exist: $project_dir" >&2
          exit 1
        fi

        if ! tmux new-session -d -s "$session_name" -n server-config -c "$project_dir"; then
          # Another connection may have created this session at the same time.
          if tmux has-session -t "=$session_name" 2>/dev/null; then
            exec tmux attach-session -t "=$session_name"
          fi
          exit 1
        fi

        tmux split-window -h -p 17 -t "=$session_name:1.1" -c "$HOME" 'watch -n 15 wg'
        tmux new-window -d -t "=$session_name:2" -n btop -c "$HOME" btop
        tmux new-window -d -t "=$session_name:3" -n htop -c "$HOME" htop
        tmux new-window -d -t "=$session_name:4" -n root -c "$HOME" 'journalctl -fu k3s'
        tmux new-window -d -t "=$session_name:5" -n root -c "$HOME"
        tmux select-window -t "=$session_name:1"
      fi

      exec tmux attach-session -t "=$session_name"
    '';
  };
in
{
  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    substituters = [
      "https://cache.nixos-cuda.org"
    ];
    trusted-public-keys = [
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
    ];
  };
  boot.tmp.cleanOnBoot = true;
  boot.kernelPackages = lib.mkDefault latestKernelPackage;

  zramSwap.enable = true;
  services = {
    prometheus.exporters = {
      smartctl = {
        enable = true;
        listenAddress = "0.0.0.0";
      };
      node = {
        enable = true;
      };
      wireguard = {
        enable = true;
        interfaces = [ "wg-mesh" ];
        latestHandshakeDelay = true;
      };
    };
    openssh = {
      enable = true;
      openFirewall = true;
      settings = {
        PasswordAuthentication = false;
        GatewayPorts = "clientspecified";
      };
    };
    logind.settings.Login.KillUserProcesses = false;
    fail2ban = {
      enable = true;
      maxretry = 5;
      bantime = "1h";
      ignoreIP = [
        "10.0.0.0/24"
      ];
      bantime-increment.enable = true;
      bantime-increment.rndtime = "20m";
      bantime-increment.maxtime = "2d";
    };
    openiscsi = {
      enable = true;
      name = "iqn.2026-10.h3rmt:k3s";
    };
  };
  systemd.services.iscsid.serviceConfig = {
    PrivateMounts = "yes";
    BindPaths = "/run/current-system/sw/bin:/bin";
  };

  system.stateVersion = "24.11";
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 5d";
  };

  security.pam.loginLimits = [
    {
      domain = "*";
      type = "soft";
      item = "nofile";
      value = "8192";
    }
    {
      domain = "*";
      type = "hard";
      item = "nofile";
      value = "524288";
    }
  ];
  systemd.settings.Manager = {
    DefaultLimitNOFILE = "8192:524288";
  };

  time.timeZone = "Europe/Berlin";
  networking.domain = "h3rmt.dev";
  networking.useDHCP = false;

  security.protectKernelImage = true;
  security.sudo.enable = false;

  users.mutableUsers = false;
  users.users.root = {
    openssh.authorizedKeys.keys = [ config.custom.my-public-key ];
    hashedPasswordFile = config.sops.secrets.root-pass.path;
    isSystemUser = true;
  };

  programs.fish.enable = true;
  programs.fzf.keybindings = true;
  users.defaultUserShell = pkgs.fish;

  programs.tmux = {
    enable = true;
    baseIndex = 1;
    clock24 = true;
    historyLimit = 40000;
    shortcut = "Space";
    extraConfigBeforePlugins = ''
      set -g @dracula-plugins " "
      set -g @dracula-show-powerline true
      set -g @dracula-show-flags true
      set -g @dracula-refresh-rate 5
      set -g @dracula-show-left-icon hostname
    '';
    plugins = with pkgs.tmuxPlugins; [
      cpu
      dracula
    ];
    terminal = "xterm-256color";
    extraConfig = ''
      set -s escape-time 10         # faster command sequences
      set -g display-panes-time 800 # slightly longer pane indicators display time
      set -g display-time 1000      # slightly longer status messages display time
      set -g status-interval 10     # redraw status line every 10 seconds
      set -g repeat-time 50         # dont allow fast key repetition
      set -g renumber-windows on
      set -g mouse on

      unbind '"'
      unbind %

      bind | split-window -hc "#{pane_current_path}"
      bind - split-window -vc "#{pane_current_path}"

      bind -r "<" swap-window -d -t -1
      bind -r ">" swap-window -d -t +1

      set -g set-clipboard on

      bind c new-window -c "#{pane_current_path}"

      set -g @yank_action 'copy-pipe-no-clear'
      set -g exit-empty off

      bind C-p previous-window
      bind C-n next-window

      bind r source-file /etc/tmux.conf \; display "Reloaded!"
    '';
  };

  environment.systemPackages = with pkgs; [
    git
    micro
    btop
    htop
    tmux
    tmuxWorkspace
    fail2ban
    curl
    wget
    unzip
    tree
    ripgrep
    nix-output-monitor
    dig
    jq
    openssl
    nmap
    ncdu
    k9s
    smartmontools
    nfs-utils
    iptables
    wireguard-tools
    nvtop
    nvidia-container-toolkit
    openiscsi
    util-linux
    nfs-utils
  ];
}

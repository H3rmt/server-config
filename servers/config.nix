{ lib, ... }:
{
  options = {
    custom = lib.mkOption {
      description = "Custom configuration options.";
      type = lib.types.submodule {
        options = {
          nameservers = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            description = "Nameservers for DNS";
          };
          nameservers-hetzner = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            description = "Hetzner Nameservers for DNS";
          };
          my-public-key = lib.mkOption {
            type = lib.types.str;
            description = "Public Key for my devices";
          };
          server = lib.mkOption {
            type = lib.types.attrsOf (
              lib.types.submodule {
                options = {
                  public-ip-v4 = lib.mkOption {
                    type = lib.types.str;
                    description = "Public IPv4 for server";
                  };
                  public-ip-v6 = lib.mkOption {
                    type = lib.types.str;
                    description = "Public IPv6 for server";
                  };
                  wireguard-mesh-ip = lib.mkOption {
                    type = lib.types.str;
                    description = "Private IPv4 address for the host WireGuard mesh";
                  };
                  wireguard-mesh-ipv6 = lib.mkOption {
                    type = lib.types.str;
                    description = "Private ULA IPv6 address for the host WireGuard mesh";
                  };
                  wireguard-mesh-public-key = lib.mkOption {
                    type = lib.types.str;
                    description = "Public key for the host WireGuard mesh";
                  };
                  wireguard-mesh-endpoint = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    description = "Public IPv4 endpoint for the host WireGuard mesh; null for NATed hosts";
                  };
                };
              }
            );
            description = "Server configurations.";
          };
        };
      };
    };
  };

  config = {
    custom = {
      my-public-key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAA/Iusb9djUIvujvzUhkjW7cKysbuNwJPNd/zjmZc+t";
      server = {
        "ovh-1" = {
          public-ip-v4 = "37.187.250.146";
          public-ip-v6 = "2001:41d0:c:292::1";
          wireguard-mesh-ip = "10.41.0.2";
          wireguard-mesh-ipv6 = "fd10::2";
          wireguard-mesh-public-key = "4qI0V9ga8juIxR+GNBxFoXsekMjwFFVEnT7bGN8XX3s=";
          wireguard-mesh-endpoint = "37.187.250.146";
        };
        "home-2" = {
          wireguard-mesh-ip = "10.41.0.4";
          wireguard-mesh-ipv6 = "fd10::4";
          wireguard-mesh-public-key = "ACmIiBPx5VvF/00f3fw437ldpjCsonXFBF9OVAOioXE=";
        };
        "raspi" = {
          wireguard-mesh-ip = "10.41.0.5";
          wireguard-mesh-ipv6 = "fd10::5";
          wireguard-mesh-public-key = "gHOGJBa6YxnJ3ktVHrlGjaEW0/f5zD9d5Ay5sKJcqVo=";
        };
        "hetzner-1" = {
          public-ip-v4 = "167.235.249.79";
          public-ip-v6 = "2a01:4f8:c014:532f::1";
          wireguard-mesh-ip = "10.41.0.1";
          wireguard-mesh-ipv6 = "fd10::1";
          wireguard-mesh-public-key = "duJtNNs+exPaktvCajkMI+AvMF6TFJZnsQpiUdfK0FY=";
          wireguard-mesh-endpoint = "167.235.249.79";
        };
        "racknerd-1" = {
          public-ip-v4 = "192.210.233.50";
          public-ip-v6 = "";
          wireguard-mesh-ip = "10.41.0.3";
          wireguard-mesh-ipv6 = "fd10::3";
          wireguard-mesh-public-key = "6iuZEwswteeyGSToa1K33Qos8RZXfa7/bdwPcN0ZBiQ=";
          wireguard-mesh-endpoint = "192.210.233.50";
        };
      };
      nameservers-hetzner = [
        "2a01:4ff:ff00::add:1"
        "185.12.64.1"
        "185.12.64.2"
        # "2a01:4ff:ff00::add:2"
      ];
      nameservers = [
        "2606:4700:4700::1111"
        "1.1.1.1"
        "9.9.9.9"
        # "2001:4860:4860::8844"
      ];
    };
  };
}

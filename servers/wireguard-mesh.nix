{
  config,
  lib,
  ...
}:
let
  hostname = config.networking.hostName;
  local = config.custom.server.${hostname};
  peers = lib.filterAttrs (name: _: name != hostname) config.custom.server;
in
{
  systemd.network = {
    netdevs."30-wg-mesh" = {
      netdevConfig = {
        Name = "wg-mesh";
        Kind = "wireguard";
      };
      wireguardConfig = {
        PrivateKeyFile = config.sops.secrets.wireguard-mesh-private.path;
        ListenPort = 51821;
      };
      wireguardPeers = lib.mapAttrsToList (
        _: peer:
        {
          PublicKey = peer.wireguard-mesh-public-key;
          AllowedIPs = [ "${peer.wireguard-mesh-ip}/32" ];
        }
        // lib.optionalAttrs (peer.wireguard-mesh-endpoint != null) {
          Endpoint = "${peer.wireguard-mesh-endpoint}:51821";
        }
        // lib.optionalAttrs (hostname == "home-2") {
          PersistentKeepalive = 25;
        }
      ) peers;
    };
    networks."30-wg-mesh" = {
      matchConfig.Name = "wg-mesh";
      address = [ "${local.wireguard-mesh-ip}/24" ];
      linkConfig.RequiredForOnline = "no";
    };
  };

  networking.firewall = {
    allowedUDPPorts = [ 51821 ];
    interfaces."wg-mesh" = {
      allowedTCPPorts = [ 9100 9633 ]
        ++ lib.optionals (lib.elem hostname [ "hetzner-1" "ovh-1" ]) [
          2379
          2380
        ];
      allowedUDPPorts = [ 8472 ];
    };
  };
}

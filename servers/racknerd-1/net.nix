{ config, ... }:
{
  systemd.network = {
    enable = true;
    networks."10-eth" = {
      matchConfig.MACAddress = "00:16:3c:c6:01:91";
      dns = config.custom.nameservers;
      address = [
        "${config.custom.server."racknerd-1".public-ip-v4}/27"
      ];
      routes = [
        {
          Gateway = "192.210.233.33";
          GatewayOnLink = true;
        }
      ];
      linkConfig.RequiredForOnline = "yes";
    };
  };
}

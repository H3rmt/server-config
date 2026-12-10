{ config, ... }:
{
  systemd.network = {
    enable = true;
    networks."10-eth" = {
      matchConfig.Name = "eth0";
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
    links."10-eth" = {
      matchConfig.PermanentMACAddress = "00:16:3c:c6:01:91";
      linkConfig.Name = "eth0";
    };
  };
}

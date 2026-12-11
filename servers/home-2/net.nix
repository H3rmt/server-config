{ config, ... }:
{
  systemd.network = {
    enable = true;
    networks."10-eth" = {
      matchConfig.MACAddress = "30:9c:23:ce:db:65";
      dns = config.custom.nameservers;
      address = [
        "192.168.187.12/32"
      ];
      routes = [
        {
          Gateway = "192.168.187.1";
          GatewayOnLink = true;
        }
      ];
      linkConfig.RequiredForOnline = "yes";
    };
  };
}

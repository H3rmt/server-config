{ config, ... }:
{
  systemd.network = {
    enable = true;
    links."10-main-uplink" = {
      matchConfig.MACAddress = "30:9c:23:ce:db:65";
      linkConfig.Name = "main-uplink";
    };
    networks."10-main-uplink" = {
      matchConfig.Name = "main-uplink";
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

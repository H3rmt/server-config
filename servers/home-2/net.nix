{ ... }:
{
  systemd.network = {
    enable = true;
    links."10-main-uplink" = {
      matchConfig.MACAddress = "30:9c:23:ce:db:65";
      linkConfig.Name = "main-uplink";
    };
    networks."10-main-uplink" = {
      matchConfig.Name = "main-uplink";
      # home-2's uplink is IPv4-only; avoid relying on unreachable IPv6 DNS.
      dns = [
        "1.1.1.1"
        "9.9.9.9"
      ];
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

{ inputs, pkgs, ... }:
let
  nixvirt = inputs.nix-virt;
  debianIso = pkgs.fetchurl {
    url = "https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-13.8.0-amd64-netinst.iso";
    sha256 = "sha256-N3DHpUiQ91dKaKi0AuVTgGqB1rzPs3lVTKrTqahXkx4=";
  };
  devices = {
    serial = [
      {
        type = "pty";
        target = {
          type = "isa-serial";
          port = 0;
        };
      }
    ];
    console = [
      {
        type = "pty";
        target = {
          type = "serial";
          port = 0;
        };
      }
    ];
  };
in
{
  systemd.tmpfiles.rules = [
    "d /opt/vms 0755 root root -"
  ];
  virtualisation.libvirt = {
    enable = true;
    connections."qemu:///system".networks = [
      {
        active = true;
        restart = true;
        definition = nixvirt.lib.network.writeXML (
          nixvirt.lib.network.templates.bridge {
            name = "default";
            uuid = "75b66db6-b34e-4774-b0f2-18e3645c63e2";
            bridge_name = "virbr0";
            subnet_byte = 113;
          }
        );
      }
    ];
    connections."qemu:///system".pools = [
      {
        active = true;
        restart = true;
        definition = nixvirt.lib.pool.writeXML {
          name = "vms";
          uuid = "a6b563b5-6ad5-41b5-9cd8-d75777c6479a";
          type = "dir";
          target.path = "/opt/vms";
        };
        volumes = [
          {
            definition = nixvirt.lib.volume.writeXML {
              name = "one.qcow2";
              capacity = {
                count = 100;
                unit = "GiB";
              };
              target.format.type = "qcow2";
            };
          }
          {
            definition = nixvirt.lib.volume.writeXML {
              name = "two.qcow2";
              capacity = {
                count = 120;
                unit = "GiB";
              };
              target.format.type = "qcow2";
            };
          }
        ];
      }
    ];
    connections."qemu:///system".domains = [
      {
        active = true;
        restart = true;
        definition =
          let
            base = nixvirt.lib.domain.templates.linux {
              name = "minecraft-savi";
              uuid = "b641164c-7102-4d9c-9407-676f46d8d765";
              vcpu.count = 6;
              memory = {
                count = 12;
                unit = "GiB";
              };
              storage_vol = {
                pool = "vms";
                volume = "one.qcow2";
              };
              install_vol = "${debianIso}";
              bridge_name = "virbr0";
              virtio_video = false;
            };
          in
          nixvirt.lib.domain.writeXML (base // { devices = base.devices // devices; });
      }
    ];
  };

  virtualisation.libvirtd.allowedBridges = [ "virbr0" ];
  virtualisation.libvirtd.firewallBackend = "nftables";
}

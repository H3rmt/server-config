{ inputs, pkgs, ... }:
let
  lib = pkgs.lib;
  nixvirt = inputs.nix-virt;

  cloudImages.debian13 = pkgs.fetchurl {
    url = "https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2";
    # Replace with the actual sha256 when building:
    sha256 = "sha256-nt22PKeToCvoNk/FE+kYywIiKbhEY1fwST1CVpALTZ8=";
  };

  # Public key selected for root access to the Debian cloud VMs.
  rootSshPublicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAA/Iusb9djUIvujvzUhkjW7cKysbuNwJPNd/zjmZc+t";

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

  vms = [
    {
      name = "minecraft-savi";
      disk = {
        name = "one.qcow2";
        sizeGiB = 100;
        cloudImg = cloudImages.debian13;
      };
      domain = {
        uuid = "b641164c-7102-4d9c-9407-676f46d8d765";
        vcpu.count = 6;
        memory = {
          count = 12;
          unit = "GiB";
        };
        bridge_name = "virbr0";
        net_iface_mac = "52:54:00:f5:b0:94";
        virtio_video = false;
      };
    }
    {
      # Keep provisioning the second disk as before. Add a `domain` attribute
      # when this disk is ready to be defined as a libvirt VM.
      name = "two";
      disk = {
        name = "two.qcow2";
        sizeGiB = 120;
        cloudImg = cloudImages.debian13;
      };
      domain = null;
    }
  ];

  diskPath = vm: "/opt/vms/${vm.disk.name}";
  provisionedMarker = vm: "/opt/vms/.provisioned-${vm.name}-debian13";

  cloudInitSeed =
    vm:
    pkgs.runCommand "${vm.name}-cloud-init-seed.iso"
      {
        nativeBuildInputs = [ pkgs.cloud-utils ];
      }
      ''
        cat > user-data <<'EOF'
        #cloud-config
        disable_root: false
        ssh_pwauth: false
        users:
          - default
          - name: root
            lock_passwd: true
            ssh_authorized_keys:
              - "${rootSshPublicKey}"
        EOF

        cat > meta-data <<'EOF'
        instance-id: iid-${vm.name}-network-v4
        local-hostname: ${vm.name}
        EOF

        cat >> user-data <<'EOF'
        network:
          config: disabled
        write_files:
          - path: /etc/systemd/network/10-enp1s0.network
            permissions: '0644'
            content: |
              [Match]
              MACAddress=${vm.domain.net_iface_mac}

              [Network]
              DHCP=ipv4
        runcmd:
          - [systemctl, restart, systemd-networkd]
        EOF

        cloud-localds --filesystem iso "$out" user-data meta-data
      '';

  provisionService = vm: {
    name = "provision-vm-${vm.name}-disk";
    value = {
      description = "Provision ${vm.name} disk in /opt/vms";
      wantedBy = [ "nixvirt.service" ];
      before = [ "nixvirt.service" ];
      after = [
        "systemd-tmpfiles-setup.service"
        "libvirtd.service"
      ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = pkgs.writeShellScript "provision-${vm.name}-disk" ''
          set -euo pipefail
          if [ ! -f "${provisionedMarker vm}" ]; then
            tmpDisk="${diskPath vm}.tmp"
            ${pkgs.qemu-utils}/bin/qemu-img convert -O qcow2 "${vm.disk.cloudImg}" "$tmpDisk"
            ${pkgs.qemu-utils}/bin/qemu-img resize "$tmpDisk" "${toString vm.disk.sizeGiB}G"
            mv "$tmpDisk" "${diskPath vm}"
            touch "${provisionedMarker vm}"
          fi
        '';
      };
    };
  };

  volume = vm: {
    definition = nixvirt.lib.volume.writeXML {
      name = vm.disk.name;
      capacity = {
        count = vm.disk.sizeGiB;
        unit = "GiB";
      };
      target.format.type = "qcow2";
    };
  };

  domain = vm: {
    active = true;
    restart = true;
    definition =
      let
        base = nixvirt.lib.domain.templates.linux (
          vm.domain
          // {
            name = vm.name;
            storage_vol = {
              pool = "vms";
              volume = vm.disk.name;
            };
            install_vol = toString (cloudInitSeed vm);
          }
        );
      in
      nixvirt.lib.domain.writeXML (base // { devices = base.devices // devices; });
  };
in
{
  systemd.tmpfiles.rules = [
    "d /opt/vms 0755 root root -"
  ];

  systemd.services = builtins.listToAttrs (map provisionService vms);

  virtualisation.libvirt = {
    enable = true;
    connections."qemu:///system" = {
      networks = [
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
      pools = [
        {
          active = true;
          restart = true;
          definition = nixvirt.lib.pool.writeXML {
            name = "vms";
            uuid = "a6b563b5-6ad5-41b5-9cd8-d75777c6479a";
            type = "dir";
            target.path = "/opt/vms";
          };
          volumes = map volume vms;
        }
      ];
      domains = map domain (lib.filter (vm: vm.domain != null) vms);
    };
  };

  virtualisation.libvirtd.allowedBridges = [ "virbr0" ];
  virtualisation.libvirtd.firewallBackend = "nftables";
}

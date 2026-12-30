# Home device monitoring

This directory contains the device-side deployment for the two non-NixOS home
devices. It deliberately does not expose a metrics port on the public
interface and does not require Docker.

## Current cluster limitation

The `next` branch currently deploys only the VictoriaMetrics operator under
`flux/apps/monitoring`; it does not contain a Prometheus, vmagent, Grafana,
Service, PVC, or scrape configuration. Consequently this change does not move
or replace a monitoring data volume. The files below provide the scrape job
and alert rules, but they must be merged into the actual monitoring workload
once that workload is restored or its separate repository is supplied.

Do not apply `prometheus/home-devices.yml` unchanged: replace every
`CHANGE_ME` value with a LAN address or hostname. The metrics endpoints must be
reachable from a pod scheduled on `location=home`, not from the cloud nodes.

The generated scrape job uses ordinary Prometheus `static_configs`, which is
also accepted by VictoriaMetrics' Prometheus-compatible configuration. If the
real deployment uses `VMStaticScrape` or another operator CR instead, translate
the same three targets and labels into that existing mechanism rather than
creating a second Prometheus.

## Deploy the devices

1. Copy `inventory/hosts.example.yml` to `inventory/hosts.yml`.
2. Supply the LAN names/addresses, SSH users and (preferably) an SSH key.
3. Run:

   ```sh
   ansible-playbook -i ansible/inventory/hosts.yml ansible/site.yml
   ```

To update installed packages on both devices, run the separate update playbook:

```sh
ansible-playbook -i ansible/inventory/hosts.yml ansible/update.yml
```

It uses a safe APT upgrade on the Pi and upgrades packages reported by `opkg`
on the receiver. It does not reboot either device.

The Pi play installs the distribution `prometheus-node-exporter` package and
binds it to the configured address. The receiver play installs a small
Python standard-library exporter. It does not assume a Python version,
architecture, exporter binary, or init system beyond checking what is
available. For this receiver, which uses classic SysV init and `/etc/rc3.d`,
it installs `/etc/init.d/home-receiver-exporter`, creates the runlevel 3
start link, and starts it through the SysV service interface.

The playbook also installs `metrics-renderer.py` as a temporary SysV service.
For now it only loops and touches
`/var/lib/home-monitoring/renderer-success`; it does not render a dashboard
yet. Its interval is controlled by `receiver_renderer_interval_seconds`.

The receiver playbook supports `opkg` bootstrapping. It disables fact
gathering initially, checks for `/usr/bin/python3` using Ansible's SSH `raw`
transport, installs `receiver_python_package` (default: `python3`) with
`opkg` if needed, and only then starts using normal Ansible modules. The SSH
user therefore needs root access or passwordless sudo, and the configured
opkg feeds must contain the selected Python package.

If Ansible cannot bootstrap because the receiver has no usable Python module,
use the SSH fallback (the receiver still needs `python3`, version 3.6 or
newer):

```sh
ansible/scripts/install-receiver-exporter.sh RECEIVER_LAN SSH_USER RECEIVER_LAN
```

This uses only `ssh`, `scp`, and `sudo`; it does not install a Python package.

The receiver's dashboard renderer must call the supplied success hook after a
successful framebuffer render:

```sh
/opt/home-monitoring/renderer-success
```

The OTBR settings are variables on the `otbr-pi` inventory host. They model
the native `ot-br-posix` installation without assuming the radio or network
interface:

```yaml
otbr_repo_url: https://github.com/openthread/ot-br-posix.git
otbr_repo_dir: /opt/ot-br-posix
otbr_repo_depth: 1
otbr_infra_if_name: wlan0
otbr_thread_if_name: wpan0
otbr_radio_url: spinel+hdlc+uart:///dev/ttyACM0
otbr_agent_service: otbr-agent
otbr_agent_defaults: /etc/default/otbr-agent
```

These values correspond to the upstream native flow:

```sh
apt install git
git clone --recursive --depth=1 "$otbr_repo_url" "$otbr_repo_dir"
cd "$otbr_repo_dir"
./script/bootstrap
INFRA_IF_NAME="$otbr_infra_if_name" ./script/setup
service "$otbr_agent_service" status
```

The radio URL belongs in `OTBR_AGENT_OPTS` in
`$otbr_agent_defaults`. Replace the example `/dev/ttyACM0` with the actual RCP
device. These are configuration variables only; no OTBR deployment is claimed
until a compatible Thread RCP, its firmware, the correct radio path, and the
correct infrastructure interface are supplied.

Set `otbr_enabled: true` on `otbr-pi` to run the native installation tasks.
Those tasks install Git, clone the repository recursively, run
`script/bootstrap`, run `script/setup` with `otbr_infra_if_name`, configure
`OTBR_AGENT_OPTS`, and enable/start `otbr-agent`. Bootstrap is skipped after its
completion marker is created. When Ansible updates the OTBR checkout to a new
revision, it reruns `script/setup` to rebuild and install OTBR, then restarts
`otbr-agent` and `otbr-web`.

The Pi role also manages `/etc/systemd/system/otbr-agent.service.d/txpower.conf`
and `/usr/local/sbin/otbr-set-txpower`. The `ExecStartPost` helper polls
`ot-ctl` until the agent control socket responds, then applies
`raspi_otbr_txpower_dbm` and returns the setter's exit status. The current
SONOFF Dongle Lite MG21 reports one dBm below the value passed to the setter
(for example, setting 8 reports 7); that readback difference is not treated as
a failure. Recheck the radio behavior if the RCP or firmware is replaced.

## Raspberry Pi Bluetooth proxy

The optional `bt-proxy` setup runs
[`denvera/bt-proxy`](https://github.com/denvera/bt-proxy) on the Pi and exposes
its Bluetooth adapter as an ESPHome-compatible BLE proxy. This lets Home
Assistant use the Pi's adapter as an additional scanner alongside its local USB
adapter. It is unrelated to OTBR and does not require passing the Pi's USB
device into the Home Assistant pod.

Before enabling it, identify the Bluetooth interface for the USB adapter on
the Pi (for example, `hci1` if the Pi's built-in radio is `hci0`):

```sh
ls /sys/class/bluetooth
bluetoothctl list
```

Set these variables on the Pi inventory host, using the adapter and LAN address
that are actually present:

```yaml
raspi_bt_proxy_enabled: true
raspi_bt_proxy_repo_url: https://github.com/denvera/bt-proxy.git
raspi_bt_proxy_repo_dir: /opt/bt-proxy
raspi_bt_proxy_version: HEAD
raspi_bt_proxy_adapter: hci1
raspi_bt_proxy_bind_address: 192.168.187.15
raspi_bt_proxy_name: raspi-bt-proxy
raspi_bt_proxy_port: 6053
```

When enabled, Ansible installs BlueZ and Python, clones the repository, creates
a virtual environment, installs the project and dependencies, installs a
systemd unit, and enables/starts the service. It also manages a systemd drop-in
that starts `bluetoothd` with `--experimental`, which BlueZ requires for passive
scanning. Ansible restarts Bluetooth when that configuration changes. The
configured BlueZ package and kernel must still meet bt-proxy's minimum versions
(BlueZ 5.56 and Linux 5.10). The proxy binds its API and mDNS advertisement to
`raspi_bt_proxy_bind_address`. Home Assistant should discover it through mDNS
under **Settings > Devices & services**; if it does not, add it through the
ESPHome integration using the Pi's LAN address and configured TCP port.

## Raspberry Pi WireGuard mesh

The Pi role installs `wireguard-tools`, generates a persistent private key on
the Pi, configures `wg-mesh` at `10.41.0.5/24` and `fd10::5/128`, and starts it
with `wg-quick@wg-mesh`. The private
key stays on the Pi. The playbook prints the corresponding public key; use it
for the `raspi` entry in `custom.server` in `servers/config.nix` so the NixOS
mesh nodes accept the Pi:

```nix
"raspi" = {
  wireguard-mesh-ip = "10.41.0.5";
  wireguard-mesh-ipv6 = "fd10::5";
  wireguard-mesh-public-key = "<public key printed by Ansible>";
  wireguard-mesh-endpoint = null;
};
```

Then deploy the updated NixOS configuration to all four mesh nodes and rerun
the Pi play. Its node exporter binds to `10.41.0.5:9100` and is ordered after
the WireGuard interface, ready to be added to the `node-exporter` scrape job.
The configured public endpoints let the Pi initiate tunnels to `hetzner-1`,
`ovh-1`, and `racknerd-1`. `home-2` has no public endpoint, so direct Pi-to-
`home-2` connectivity additionally requires a reachable endpoint for that peer
(for example, its LAN address if the Pi and `home-2` share a network).

Apply the Pi role with:

```sh
ansible-playbook -i ansible/inventory/hosts.yml ansible/full.yml --limit 192.168.187.15
```

Once the peer key is deployed, verify the tunnel with `wg show wg-mesh` on the
Pi and test `ping 10.41.0.1` and `ping -6 fd10::1` (and the other
reachable peer addresses). The WireGuard IPs are statically assigned;
WireGuard does not use DHCP to allocate mesh addresses.

Reapply the Pi play after changing the Bluetooth configuration:

```sh
ansible-playbook -i ansible/inventory/hosts.yml ansible/full.yml --limit 192.168.187.15
```

**Security note:** this project's README says its ESPHome API currently uses
plaintext without API encryption or authentication. Keep TCP port 6053 and mDNS
reachable only on a trusted LAN; do not expose the proxy to the Internet or an
untrusted network. The service is opt-in and remains disabled in the checked-in
inventory until the Pi's USB adapter interface has been verified. After setting
the verified adapter and enabling `raspi_bt_proxy_enabled`, rerun the Ansible
playbook from **Deploy the devices** above.

The exporter serves system metrics and its own renderer-health metrics on
`receiver_metrics_address:receiver_metrics_port`. A separate renderer
`/metrics` URL can be scraped by setting `renderer_metrics_url`; it is not
assumed to exist.

Disk usage is cached to avoid repeated filesystem queries on the old receiver.
Set `receiver_disk_interval_minutes` in the inventory; it is passed to the
exporter as `--disk-interval-minutes` and defaults to 5. Additional filesystem
paths can be supplied directly with repeated `--disk-path` arguments. The
exporter reads `/etc/os-info` by default and exposes each key/value as
`receiver_os_info{key="...",value="..."} 1`; JSON objects, `KEY=VALUE` files,
and plain text lines are supported. Override the path with `--os-info` if the
receiver stores it elsewhere.

## OTBR prerequisite

The Raspberry Pi still needs a compatible Thread radio (for example, a
supported USB 802.15.4/RCP device), its firmware, and correct permissions.
The Pi 2B alone cannot provide Thread radio functionality. OTBR installation,
radio selection, Thread credentials, and LAN routing remain device-specific
and are intentionally not claimed or automated here. Configure those before
expecting OTBR metrics or Thread operation.

## Connectivity checks

From a temporary pod pinned to the home node, test all configured URLs:

```sh
kubectl run home-metrics-check --rm -it --restart=Never \
  --image=curlimages/curl:8.10.1 \
  --overrides='{"spec":{"nodeSelector":{"location":"home"}}}' -- \
  sh -c 'curl -fsS http://PI_LAN_NAME_OR_IP:9100/metrics >/dev/null && \
         curl -fsS http://RECEIVER_LAN_NAME_OR_IP:9101/metrics >/dev/null'
```

If remote write is used by the real monitoring workload, also test its
cluster-internal Service from this pod (replace the namespace and Service):

```sh
curl -fsS http://PROMETHEUS_SERVICE.PROMETHEUS_NAMESPACE.svc:9090/-/ready
```

Finally query `up{job="home-devices"}` and
`receiver_renderer_success` in the existing Grafana/Prometheus UI. These are
procedures only; no live connectivity is claimed by this repository change.

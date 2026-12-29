#!/usr/bin/env bash
set -euo pipefail

echo 'Downloading Grafana dashboards...'

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(mktemp "/tmp/.dashboard-XXXXXX.json")"
trap 'rm -f "$tmp" "${tmp}.adapted"' EXIT

# smartctl-dashboard.json is maintained locally; don't overwrite it from Grafana.com.
IDS=("17869" "17347" "16888" "20417" "20842" "1860" "17251" "24570")
REVS=("10" "9" "14" "4" "3" "46" "1" "1")
OUT_NAMES=("victoriametrics-operator-dashboard.json" "traefik-dashboard.json" "longhorn-dashboard.json" "cloudnativepg-dashboard.json" "cert-manager-dashboard.json" "node-exporter-dashboard.json" "wireguard-exporter-dashboard.json" "tor.json")
UIDS=("1H179hunk" "n5bu_kv4k" "ozk-lh-mon" "cloudnative-pg" "cdhrcds8aosg0c" "rYdddlPWk" "CJRCJWNVk" "rav854j")

for i in "${!IDS[@]}"; do
  printf '\e[34m==> Downloading Grafana dashboard %s revision %s...\e[0m\n' "${IDS[$i]}" "${REVS[$i]}"
  curl --fail --location --show-error "https://grafana.com/api/dashboards/${IDS[$i]}/revisions/${REVS[$i]}/download" --output "$tmp"
  if ! jq --exit-status --arg expected_uid "${UIDS[$i]}" '.uid == $expected_uid' "$tmp" > /dev/null; then
    actual_uid="$(jq -c '.uid' "$tmp" 2>/dev/null)" || actual_uid='<invalid JSON>'
    printf '\e[31m==> Error: dashboard %s revision %s has an unexpected UID (expected %s, got %s)\e[0m\n' "${IDS[$i]}" "${REVS[$i]}" "${UIDS[$i]}" "$actual_uid" >&2
    exit 1
  fi
  jq_filter="${script_dir}/${IDS[$i]}.jq"
  if [[ -f "$jq_filter" ]]; then
    jq -f "$jq_filter" "$tmp" > "${tmp}.adapted"
    printf '\e[32m==> Adjusted dashboard using %s\e[0m\n' "${IDS[$i]}.jq"
    mv "${tmp}.adapted" "$tmp"
  fi
  mv "$tmp" "${script_dir}/out/${OUT_NAMES[$i]}"
  printf '\e[32m==> Downloaded Grafana dashboard %s revision %s to %s\e[0m\n\n' "${IDS[$i]}" "${REVS[$i]}" "${OUT_NAMES[$i]}"
done

#!/usr/bin/env sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$repo_root/servers"

if command -v nproc >/dev/null 2>&1; then
  cpu_count=$(nproc)
else
  cpu_count=$(getconf _NPROCESSORS_ONLN)
fi
max_jobs=$((cpu_count / 2))
if [ "$max_jobs" -lt 1 ]; then
  max_jobs=1
fi

echo "Building all NixOS configurations (up to $max_jobs parallel jobs)..."
exec nix build --no-link --cores 1 --max-jobs "$max_jobs" \
  .#nixosConfigurations.ovh-1.config.system.build.toplevel \
  .#nixosConfigurations.home-2.config.system.build.toplevel \
  .#nixosConfigurations.hetzner-1.config.system.build.toplevel \
  .#nixosConfigurations.racknerd-1.config.system.build.toplevel

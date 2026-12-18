#!/bin/bash
set -euo pipefail
for tool in tini start.sh immich-healthcheck mktemp rm; do
    command -v "$tool" >/dev/null || { echo "Missing upstream tool: $tool" >&2; exit 1; }
done
for script in /opt/vegito/container-{storage-check,entrypoint}.sh; do
    test -x "$script"
    bash -n "$script"
done
test -s /LICENSE

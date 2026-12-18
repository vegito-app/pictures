#!/bin/bash
set -euo pipefail
/opt/vegito/container-storage-check.sh
if [[ ${1:-} == check-storage ]]; then exit 0; fi
exec "$@"

#!/usr/bin/env bash
# Offline tests. Never contact an engine, mount a NAS, or use the real .env.
set -euo pipefail
cd "$(dirname "$0")/.."
for f in container-*.sh scripts/*.sh tests/*.sh; do bash -n "$f"; done
t=$(mktemp -d)
trap 'rm -rf -- "$t"' EXIT
mkdir "$t/scripts" "$t/data"
cp scripts/install.sh "$t/scripts/"
cp .env.example docker-compose*.yml "$t/"
(
    cd "$t"
    unset COMPOSE_FILE COMPOSE_PROJECT_NAME DB_PASSWORD IMMICH_BIND_IP IMMICH_PORT PHOTO_STORAGE_ID
    if docker compose --env-file .env.example config --quiet 2>/dev/null; then
        echo 'Missing password accepted' >&2; exit 1
    fi
    ./scripts/install.sh
    grep -Eq '^DB_PASSWORD=[a-f0-9]{64}$' .env
    cp .env first
    ./scripts/install.sh
    cmp first .env
    for mode in bind nfs; do
        if [[ $mode == nfs ]]; then
            sed 's/^COMPOSE_FILE=.*/COMPOSE_FILE=docker-compose.yml:docker-compose.nfs.yml/' first >.env
        fi
        docker compose config --format json > plan.json
        jq -e --arg mode "$mode" '
          .services as $s |
          ($s["immich-server"].volumes | map(select(.target == "/data"))) as $data |
          ($s | length == 4) and ($data | length == 1) and
          ($s["immich-server"].ports[0].host_ip == "127.0.0.1") and
          ([$s[] | .ports[]?] | length == 1) and
          ($s.database.volumes[0].source == "postgres-data") and
          ($s.database.volumes[0].type == "volume") and
          ($s["immich-machine-learning"].environment.DB_PASSWORD == null) and
          (if $mode == "bind" then
             $data[0].type == "bind" and $data[0].bind.create_host_path == false
           else
             $data[0].source == "nas-photos" and $data[0].volume.nocopy and
             .volumes["nas-photos"].driver_opts.type == "nfs"
           end)' plan.json >/dev/null
    done
)
source ./container-storage-check.sh
export PHOTO_STORAGE_ID=expected
reject() {
    if (check_storage "$t/data" "$t/mountinfo") 2>/dev/null; then
        echo "Storage check unexpectedly passed: $1" >&2; exit 1
    fi
}
echo expected > "$t/data/.vegito-pictures"
: > "$t/mountinfo"
reject 'missing mount'
echo "1 0 0:1 / $t/data rw - ext4 /dev/ssd rw" > "$t/mountinfo"
reject 'local fallback'
echo "1 0 0:1 / $t/data rw shared:1 - nfs4 nas:/volume1/photos rw" > "$t/mountinfo"
rm "$t/data/.vegito-pictures"
reject 'missing marker'
echo wrong > "$t/data/.vegito-pictures"
reject 'wrong export'
echo expected > "$t/data/.vegito-pictures"
check_storage "$t/data" "$t/mountinfo"
[[ -z $(find "$t/data" -name '.vegito-check.*') ]]

export VERSION=v0.0.1
export USE_REGISTRY_CACHE=true ENABLE_LOCAL_CACHE=false
docker buildx bake -f docker-bake.ci.hcl -f docker-bake.hcl --print vegito-pictures-ci > "$t/bake.json"
jq -e '
  (.target | length == 2) and
  ([.target[] | .platforms | sort == ["linux/amd64","linux/arm64"]] | all) and
  ([.target[].tags[] | split(":")[-1]] | sort == ["server-latest","server-v0.0.1"]) and
  ([.target[] | ."cache-to"[]?] | length == 1)' "$t/bake.json" >/dev/null
base=$(sed -n 's/^ARG SERVER_BASE=//p' Dockerfile)
grep -Fq "docker-image://$base" docker-bake.hcl
grep -Fq "immich-machine-learning:${base##*:}" docker-compose.yml
echo 'OK: init, Compose bind/NFS, storage guards, Bake platforms, tags and cache'

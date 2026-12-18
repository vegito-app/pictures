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
    unset PHOTO_STORAGE_MODE UPLOAD_LOCATION STORAGE NAS_ADDRESS NAS_EXPORT NFS_VERSION
    for mode in ssd bind nfs; do
        mkdir "$mode"
        cp -R scripts .env.example docker-compose*.yml "$mode/"
        cd "$mode"
        STORAGE="$mode" ./scripts/install.sh
        grep -Eq '^DB_PASSWORD=[a-f0-9]{64}$' .env
        cp .env first
        ./scripts/install.sh
        cmp first .env
        if [[ $mode == ssd ]]; then
            grep -Fxq vegito-pictures-ssd .containers/data/.vegito-pictures
        else
            [[ ! -e .containers ]]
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
          ($s["immich-server"].environment.PHOTO_STORAGE_MODE ==
            (if $mode == "ssd" then "ssd" else "nfs" end)) and
          (if $mode == "ssd" then
             $data[0].type == "bind" and ($data[0].source | endswith("/.containers/data")) and
             $data[0].bind.create_host_path == false
           elif $mode == "bind" then
             $data[0].source == "/mnt/immich" and
             $data[0].type == "bind" and $data[0].bind.create_host_path == false
           else
             $data[0].source == "nas-photos" and $data[0].volume.nocopy and
             .volumes["nas-photos"].driver_opts.type == "nfs"
           end)' plan.json >/dev/null
        cd ..
    done
    mkdir -p .containers/data
    echo original > .containers/data/photo
    if ./scripts/install.sh 2>/dev/null; then exit 1; fi
    [[ ! -e .env && ! -e .containers/data/.vegito-pictures ]]
    grep -Fxq original .containers/data/photo
)
source ./container-storage-check.sh
export PHOTO_STORAGE_ID=expected PHOTO_STORAGE_MODE=nfs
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
PHOTO_STORAGE_MODE=ssd check_storage "$t/data" "$t/mountinfo"
PHOTO_STORAGE_MODE=invalid reject 'unknown storage mode'
echo "1 0 0:1 / $t/data rw shared:1 - nfs4 nas:/volume1/photos rw" > "$t/mountinfo"
PHOTO_STORAGE_MODE=ssd reject 'NFS in SSD mode'
rm "$t/data/.vegito-pictures"
reject 'missing marker'
echo wrong > "$t/data/.vegito-pictures"
reject 'wrong export'
echo expected > "$t/data/.vegito-pictures"
check_storage "$t/data" "$t/mountinfo"
[[ -z $(find "$t/data" -name '.vegito-check.*') ]]

export VERSION=v0.0.1
export USE_REGISTRY_CACHE=true ENABLE_LOCAL_CACHE=false
docker buildx bake -f docker-bake.hcl --print > "$t/local.json"
jq -e '.target["vegito-pictures-server"].tags[0] | endswith(":server-v0.0.1")' "$t/local.json" >/dev/null
docker buildx bake -f docker-bake.hcl -f docker-bake.ci.hcl --print vegito-pictures-ci > "$t/bake.json"
jq -e '
  (.target | length == 2) and
  ([.target[] | .platforms | sort == ["linux/amd64","linux/arm64"]] | all) and
  ([.target[].tags[] | split(":")[-1]] | sort == ["server-latest","server-v0.0.1"]) and
  ([.target[] | ."cache-to"[]?] | length == 1)' "$t/bake.json" >/dev/null
base=$(sed -n 's/^ARG SERVER_BASE=//p' Dockerfile)
grep -Fq "docker-image://$base" docker-bake.hcl
grep -Fq "immich-machine-learning:${base##*:}" docker-compose.yml
echo 'OK: init, Compose SSD/bind/NFS, storage guards, Bake platforms, tags and cache'

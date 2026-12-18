#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -e .env || -L .env ]]; then
    echo ".env already exists. Preserving storage settings and database password."
    exit 0
fi
umask 077
mode=${STORAGE:-ssd}
case "$mode" in
    ssd|bind|nfs) ;;
    *) echo "STORAGE must be ssd, bind or nfs" >&2; exit 2 ;;
esac
password=$(openssl rand -hex 32)
[[ ${#password} == 64 ]]
tmp=$(mktemp .env.XXXXXXXX)
trap 'rm -f -- "$tmp"' EXIT
while IFS= read -r line; do
    case "$line" in
        DB_PASSWORD=*) line="DB_PASSWORD=$password" ;;
        COMPOSE_FILE=*) if [[ $mode == nfs ]]; then line='COMPOSE_FILE=docker-compose.yml:docker-compose.nfs.yml'; fi ;;
        PHOTO_STORAGE_MODE=*) if [[ $mode != ssd ]]; then line='PHOTO_STORAGE_MODE=nfs'; fi ;;
        PHOTO_STORAGE_ID=*) if [[ $mode != ssd ]]; then line='PHOTO_STORAGE_ID=vegito-pictures-vanves'; fi ;;
        UPLOAD_LOCATION=*) if [[ $mode != ssd ]]; then line='UPLOAD_LOCATION=/mnt/immich'; fi ;;
    esac
    printf '%s\n' "$line"
done < .env.example > "$tmp"
if [[ $mode == ssd ]]; then
    # Provision only a brand new local directory. Never label an existing library.
    root=.containers/data
    marker=$root/.vegito-pictures
    if [[ -L .containers || -L $root || -L $marker ]]; then
        echo "Refusing to initialize through a symlink" >&2; exit 1
    fi
    mkdir -p .containers
    if mkdir "$root" 2>/dev/null; then
        (set -C; printf '%s\n' vegito-pictures-ssd > "$marker")
    elif [[ ! -f $marker || $(<"$marker") != vegito-pictures-ssd ]]; then
        echo "Existing $root has no matching SSD marker. Inspect before using it." >&2; exit 1
    fi
fi
ln "$tmp" .env
echo "Created .env (0600), storage=$mode. Check settings before starting."

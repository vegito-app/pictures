#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -e .env || -L .env ]]; then
    echo ".env already exists. Nothing changed."
    exit 0
fi
umask 077
password=$(openssl rand -hex 32)
[[ ${#password} == 64 ]]
tmp=$(mktemp .env.XXXXXXXX)
trap 'rm -f -- "$tmp"' EXIT
while IFS= read -r line; do
    if [[ $line == DB_PASSWORD=* ]]; then line="DB_PASSWORD=$password"; fi
    printf '%s\n' "$line"
done < .env.example > "$tmp"
ln "$tmp" .env
echo "Created .env (0600). Check the NAS, release and bind address before starting."

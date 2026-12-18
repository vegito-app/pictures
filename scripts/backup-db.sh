#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
umask 077
: "${BACKUP_DIR:?Set BACKUP_DIR to an existing absolute backup directory}"
[[ $BACKUP_DIR == /* && -d $BACKUP_DIR && -w $BACKUP_DIR ]] || exit 2
tmp=$(mktemp "$BACKUP_DIR/.immich-db.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
docker compose exec -T database pg_dump --clean --if-exists -U postgres -d immich | gzip -c > "$tmp"
gzip -t "$tmp"
dest="$BACKUP_DIR/immich-$(date -u +%Y%m%dT%H%M%SZ).sql.gz"
ln "$tmp" "$dest"
printf 'Database only: %s\n' "$dest"

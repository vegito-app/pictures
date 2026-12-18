#!/bin/bash
set -euo pipefail

fail() { echo "[vegito-pictures] $*" >&2; exit 1; }

check_storage() {
    local root=$1 table=$2 line mountpoint kind='' probe id
    while IFS= read -r line; do
        # The fifth field is the mount point. Optional fields precede " - ".
        read -r _ _ _ _ mountpoint _ <<< "$line"
        [[ $mountpoint == "$root" ]] || continue
        kind=${line#* - }
        kind=${kind%% *}
    done < "$table"
    case "$kind" in
        nfs|nfs4) ;;
        *) fail "Expected NFS at $root, found ${kind:-no mount}. Refusing local writes." ;;
    esac
    local marker="$root/.vegito-pictures"
    [[ -f "$marker" && ! -L "$marker" ]] || fail "Missing regular marker $marker"
    id=$(<"$marker")
    [[ -n ${PHOTO_STORAGE_ID:-} && "$id" == "$PHOTO_STORAGE_ID" ]] || fail "Wrong NAS marker"
    probe=$(mktemp "$root/.vegito-check.XXXXXXXX") || fail "Cannot write to NAS"
    rm -- "$probe" || fail "Cannot remove probe on NAS"
    echo "[vegito-pictures] Verified $kind storage on $root"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    check_storage /data /proc/self/mountinfo
fi

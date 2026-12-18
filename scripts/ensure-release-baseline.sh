#!/usr/bin/env bash
# local@v1.45.0 asks git describe for a predecessor after standard-version.
set -euo pipefail
if [[ $(git rev-parse --is-shallow-repository) != false ]]; then
    echo 'Full history required to identify the initial commit' >&2
    exit 1
fi
if git describe --tags --match 'v[0-9]*' --abbrev=0 HEAD >/dev/null 2>&1; then
    exit 0
fi
if [[ -n $(git tag --list 'v[0-9]*') ]]; then
    echo 'Found version tags outside this history. Inspect before bootstrapping.' >&2
    exit 1
fi
root=$(git rev-list --max-parents=0 HEAD)
[[ -n "$root" && "$root" != *$'\n'* ]] || { echo 'Expected a single project root' >&2; exit 1; }
# Seed a lightweight reference only. Never force or move an existing tag.
git push origin "$root:refs/tags/v0.0.0"

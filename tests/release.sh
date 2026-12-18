#!/usr/bin/env bash
# Reproduce the two git describe calls of local@v1.45.0 without touching GitHub.
set -euo pipefail
script="$(cd "$(dirname "$0")/.." && pwd)/scripts/ensure-release-baseline.sh"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
git init -q --bare --initial-branch=main origin.git
git init -q --initial-branch=main repo
cd repo
git config user.name test
git config user.email test@example.invalid
git config commit.gpgsign false
git remote add origin "$tmp/origin.git"
git commit -qm 'initial commit' --allow-empty
root=$(git rev-parse HEAD)
git commit -qm 'fix: allow first release' --allow-empty
git push -q origin main
bash "$script"
git fetch -q origin --tags
[[ $(git rev-parse v0.0.0) == "$root" ]]
bash "$script"
git commit -qm 'chore(release): 0.0.1' --allow-empty
git tag v0.0.1
[[ $(git describe --tags --abbrev=0 --match 'v*') == v0.0.1 ]]
[[ $(git describe --tags --abbrev=0 HEAD^) == v0.0.0 ]]
bash "$script"
[[ $(git --git-dir="$tmp/origin.git" tag -l) == v0.0.0 ]]
echo 'OK: initial version and idempotent baseline'

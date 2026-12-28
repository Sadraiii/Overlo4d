#!/usr/bin/env bash
# Rebuilds data/ from movements.py with talktofit's generator (MIT). Needs Python 3.10+ with numpy, and git.
# Usage: bash scripts/exercises3d/own/build.sh
set -euo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
COMMIT=$(sed -n 's/^COMMIT=//p' "$HERE/../fetch.sh")
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

git -C "$TMP" init --quiet
git -C "$TMP" fetch --quiet --depth 1 https://github.com/cihataykas/talktofit-3d-exercises "$COMMIT"
git -C "$TMP" checkout --quiet FETCH_HEAD
cp "$HERE/movements.py" "$TMP/motions/sets/t_overlo4d.py"
IDS=$(cd "$TMP/motions" && python3 -c 'import build; from sets.t_overlo4d import OWN; print(*OWN)')
(cd "$TMP" && python3 motions/build.py $IDS)

python3 -I "$HERE/collect.py" "$TMP" "$HERE/data"

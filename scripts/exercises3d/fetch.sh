#!/usr/bin/env bash
# Downloads the 3D exercise data (about 300 MB, not kept in git) into Resources/Exercise3D.
# Data: github.com/cihataykas/talktofit-3d-exercises (MIT; gym machine meshes from gym3d, MIT).
# Our own movements (scripts/exercises3d/own) are added to the download.
# The player in Sources/Overlo4dPlayer comes from the same commit: update them together.
# Usage: bash scripts/exercises3d/fetch.sh [--male-only]
set -euo pipefail

REPO=talktofit-3d-exercises
COMMIT=bb23e63eb1ffb52d192842584e12abadb783ffe4

fail() { echo "fetch.sh: $*" >&2; exit 1; }

VARIANT=all
case "${1:-}" in
  "") ;;
  --male-only) VARIANT=male ;;
  *) fail "unknown option '$1' (only --male-only)" ;;
esac

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
DEST="$ROOT/Resources/Exercise3D"
STAMP="$DEST/.commit"
OWN="$ROOT/scripts/exercises3d/own/data"
OWN_VERSION=$(cd "$OWN" && find . -type f | LC_ALL=C sort | xargs cat | cksum | cut -d' ' -f1)
WANT="$COMMIT $VARIANT $OWN_VERSION"

if [ -f "$STAMP" ] && [ "$(cat "$STAMP")" = "$WANT" ] && [ -f "$DEST/catalog.json" ]; then
  echo "3D exercises are up to date ($VARIANT, ${COMMIT:0:7})."
  exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/unpacked"

echo "Downloading the 3D exercises (${COMMIT:0:7})..."
curl --fail --location --silent --show-error --retry 3 \
  -o "$TMP/repo.tar.gz" "https://codeload.github.com/cihataykas/$REPO/tar.gz/$COMMIT" \
  || fail "download failed. Check the internet connection and run it again."
tar -xzf "$TMP/repo.tar.gz" -C "$TMP/unpacked" "$REPO-$COMMIT/data" \
  || fail "couldn't unpack the download."

DATA="$TMP/unpacked/$REPO-$COMMIT/data"
for item in catalog.json clips equipment rigs skins equipment/gym3d-LICENSE.txt; do
  [ -e "$DATA/$item" ] || fail "the download has no data/$item."
done
cp "$OWN"/clips/* "$DATA/clips/" && cp "$OWN"/equipment/* "$DATA/equipment/" \
  || fail "couldn't add our own exercises."
python3 -c '
import json, sys
catalog, own = (json.load(open(path, encoding="utf-8")) for path in sys.argv[1:])
json.dump(catalog + own, open(sys.argv[1], "w", encoding="utf-8"), indent=1)
' "$DATA/catalog.json" "$OWN/catalog.json" || fail "couldn't add our own exercises to the catalogue."
if [ "$VARIANT" = male ]; then
  find "$DATA/clips" "$DATA/rigs" "$DATA/skins" -type f \( -name '*-female.*' -o -name 'female.jpg' \) -delete
fi
echo "$WANT" > "$DATA/.commit"

# The stamp goes in with the data, so a copy that stops halfway is fetched again.
mkdir -p "$ROOT/Resources"
rm -rf "$DEST"
mkdir "$DEST"
cp -R "$DATA/catalog.json" "$DATA/clips" "$DATA/equipment" "$DATA/rigs" "$DATA/skins" "$DEST/" \
  || fail "couldn't copy the data to $DEST."
cp "$DATA/.commit" "$STAMP"
echo "3D exercises are ready in Resources/Exercise3D."

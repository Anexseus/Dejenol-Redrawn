#!/usr/bin/env bash
# Sæt versionen (fra release-tagget, fx v0.3.0) og byg-stemplet ind i koden før eksport.
# Brug: tools/stamp_version.sh v0.3.0
set -eu
cd "$(dirname "$0")/.."
tag="${1:-}"
ver="${tag#v}"
if [ -n "$ver" ]; then
	sed -i "s/^const VERSION := \".*\"/const VERSION := \"$ver\"/" scripts/updater.gd
fi
stamp="$(TZ=Europe/Copenhagen date '+%Y-%m-%d %H:%M')"
sed -i "s/^const BUILD := \".*\"/const BUILD := \"$stamp\"/" scripts/screens/title.gd
grep -n "^const VERSION" scripts/updater.gd
grep -n "^const BUILD" scripts/screens/title.gd

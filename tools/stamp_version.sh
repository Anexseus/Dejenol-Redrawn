#!/usr/bin/env bash
# Stamp the version (from the release tag, for example v0.3.0) and the build time into the code before export.
# Usage: tools/stamp_version.sh v0.3.0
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

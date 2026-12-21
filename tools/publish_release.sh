#!/usr/bin/env bash
# Used by the "Publish new version" button on GitHub (.github/workflows/publish.yml).
#   tools/publish_release.sh check          is everything ready? Prints the tag, e.g. v0.4.0
#   tools/publish_release.sh publish <dir>  makes the release with the files in <dir>
# The version is VERSION in scripts/updater.gd, and the notes are release-notes/<tag>.md.
# Needs GH_TOKEN and GITHUB_REPOSITORY; publish also needs GITHUB_SHA.
set -euo pipefail
cd "$(dirname "$0")/.."

fail() {
	echo "::error::$1" >&2
	exit 1
}

ver="$(sed -n 's/^const VERSION := "\(.*\)"/\1/p' scripts/updater.gd)"
[[ "$ver" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "VERSION in scripts/updater.gd is not a version number: '$ver'"
tag="v$ver"
notes="release-notes/$tag.md"

check() {
	[ "${GITHUB_REF:-refs/heads/main}" = "refs/heads/main" ] || fail "Only main can be published, not $GITHUB_REF."
	# "Not found" is the only answer that means the version is new; any other error stops.
	local err
	if err="$(gh api "repos/$GITHUB_REPOSITORY/git/ref/tags/$tag" 2>&1 > /dev/null)"; then
		fail "$tag is already published. There is no new version to publish yet."
	elif ! grep -q "HTTP 404" <<< "$err"; then
		fail "Could not ask GitHub about $tag: $err"
	fi
	[ -s "$notes" ] || fail "The release notes are missing: $notes"
}

case "${1:-}" in
	check)
		check
		echo "$tag"
		;;
	publish)
		dir="$2"
		for f in Mordor.zip Mordor-linux.zip Mordor-update.zip Mordor-linux-update.zip; do
			[ -s "$dir/$f" ] || fail "$f was not built."
		done
		check
		# A draft until all files are there, so Update Now never finds a release without them.
		# A draft left by a failed run is made again.
		gh release delete "$tag" --repo "$GITHUB_REPOSITORY" --yes 2> /dev/null || true
		gh release create "$tag" --repo "$GITHUB_REPOSITORY" --target "$GITHUB_SHA" --draft \
			--title "Dejenol Redrawn $ver" --notes-file "$notes"
		# Version 0.3.8 and older take the first zip that fits their platform, so the small ones
		# are uploaded first.
		gh release upload "$tag" --repo "$GITHUB_REPOSITORY" "$dir"/*-update.zip
		for f in "$dir"/*; do
			case "$f" in *-update.zip) continue ;; esac
			gh release upload "$tag" --repo "$GITHUB_REPOSITORY" "$f"
		done
		gh release edit "$tag" --repo "$GITHUB_REPOSITORY" --draft=false --latest
		echo "Published $tag"
		;;
	*)
		fail "Use: tools/publish_release.sh check | publish <dir>"
		;;
esac

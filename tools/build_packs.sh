#!/usr/bin/env bash
# Builds the game as a small part (exe or code pack) and a big media pack (pictures, soundfont).
#
#   tools/build_packs.sh media  [godot]   build/media/mordor-media-<n>.pck + .manifest
#   tools/build_packs.sh info   [godot]   build/media/media_pack.json for the pack in build/media
#   tools/build_packs.sh release [godot]  build/windows/Mordor.exe and build/linux/Mordor.x86_64
#   tools/build_packs.sh test   [godot]   build/test/Mordor-test.pck (only the code; run it with a
#                                         bare engine exe called Mordor-test.exe next to it)
#
# <n> is the number in tools/media_base.txt. The media pack for a number is made once and published
# as the prerelease "media-<n>" (see .github/workflows/release.yml). Pictures that are new or changed
# since then go into the small part. When that part has grown too big, or pictures have been deleted,
# add one to the number, and the next release makes a new media pack.
set -eu
what="${1:?media, info, release or test}"
GODOT="${2:-godot}"
cd "$(dirname "$0")/.."
root="$PWD"
id="$(tr -d '[:space:]' < tools/media_base.txt)"
dir="$root/build/media"
pack="$dir/mordor-media-$id.pck"
export MORDOR_MEDIA_MANIFEST="$dir/mordor-media-$id.manifest"
export MORDOR_MEDIA_INFO="$dir/media_pack.json"
repo="${GITHUB_REPOSITORY:-Anexseus/Dejenol-Redrawn}"
mkdir -p "$dir" build/windows build/linux build/test

write_info() {
	test -s "$pack"
	test -s "$MORDOR_MEDIA_MANIFEST"
	printf '{"id": %d, "file": "%s", "size": %d, "sha256": "%s", "url": "%s"}\n' "$id" "$(basename "$pack")" \
		"$(stat -c %s "$pack")" "$(sha256sum "$pack" | cut -d' ' -f1)" \
		"https://github.com/$repo/releases/download/media-$id/$(basename "$pack")" > "$MORDOR_MEDIA_INFO"
	cat "$MORDOR_MEDIA_INFO"
}

case "$what" in
media)
	rm -f "$pack" "$MORDOR_MEDIA_MANIFEST"
	MORDOR_PACK=media "$GODOT" --headless --path . --export-pack "Linux" "$pack"
	write_info
	;;
info)
	write_info
	;;
release)
	write_info
	rm -f build/windows/Mordor.exe build/linux/Mordor.x86_64
	MORDOR_PACK=code "$GODOT" --headless --path . --export-release "Windows Desktop" build/windows/Mordor.exe
	MORDOR_PACK=code "$GODOT" --headless --path . --export-release "Linux" build/linux/Mordor.x86_64
	test -s build/windows/Mordor.exe
	test -s build/linux/Mordor.x86_64
	ls -la build/windows build/linux
	;;
test)
	write_info
	rm -f build/test/Mordor-test.pck
	MORDOR_PACK=code "$GODOT" --headless --path . --export-pack "Windows Desktop" build/test/Mordor-test.pck
	test -s build/test/Mordor-test.pck
	ls -la build/test
	;;
*)
	echo "Unknown: $what" >&2
	exit 1
	;;
esac

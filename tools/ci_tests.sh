#!/usr/bin/env bash
# Kører de tests, der ikke kræver originalens data (dem kan GitHub ikke have).
# Brug: tools/ci_tests.sh [godot-kommando]
set -u
GODOT="${1:-godot}"
cd "$(dirname "$0")/.."
fail=0
echo "== Parse-tjek"
"$GODOT" --headless --path . --editor --quit > /tmp/parse.log 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error" /tmp/parse.log; then
	echo "Parse-fejl i scripts"
	fail=1
fi
# Tests uden originalens data. Tilføj nye her.
for t in updater mediapack savebak combatspeed sf2 traps gearstats statbonus optionsfit itemicons raceportraits charmopening parkering rettelser kraevdata padlayout padsheet padbuildings padshop padmenus kampvalg immersive danske_navne padlang unid_shown_art companionattack monwalk turnfight noweapon mordorlinks; do
	echo "== tests/$t.gd"
	timeout 600 xvfb-run -a "$GODOT" --path . --rendering-driver opengl3 \
		--rendering-method gl_compatibility -s "res://tests/$t.gd" > "/tmp/test_$t.log" 2>&1
	code=$?
	grep -E "^(OK|FAIL)|FEJL|SCRIPT ERROR" "/tmp/test_$t.log"
	if [ $code -ne 0 ] || grep -q "^FAIL\|SCRIPT ERROR" "/tmp/test_$t.log"; then
		echo "-> tests/$t.gd fejlede (kode $code)"
		fail=1
	fi
done
exit $fail

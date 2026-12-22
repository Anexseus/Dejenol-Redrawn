#!/usr/bin/env bash
# Runs the tests that do not need the original game's data (GitHub cannot have it).
# Usage: tools/ci_tests.sh [godot command]
set -u
GODOT="${1:-godot}"
cd "$(dirname "$0")/.."
fail=0
echo "== Parse check"
"$GODOT" --headless --path . --editor --quit > /tmp/parse.log 2>&1 || true
if grep -E "SCRIPT ERROR|Parse Error" /tmp/parse.log; then
	echo "Parse errors in scripts"
	fail=1
fi
# Tests without the original data. Add new ones here.
for t in updater mediapack savebak combatspeed sf2 traps gearstats statbonus optionsfit itemicons raceportraits charmopening parkering rettelser kraevdata padlayout padsheet padbuildings padshop padmenus kampvalg immersive danske_navne padlang unid_shown_art companionattack monwalk turnfight noweapon mordorlinks gennemgang minizoom; do
	echo "== tests/$t.gd"
	timeout 600 xvfb-run -a "$GODOT" --path . --rendering-driver opengl3 \
		--rendering-method gl_compatibility -s "res://tests/$t.gd" > "/tmp/test_$t.log" 2>&1
	code=$?
	grep -E "^(OK|FAIL)|FEJL|SCRIPT ERROR" "/tmp/test_$t.log"
	if [ $code -ne 0 ] || grep -q "^FAIL\|SCRIPT ERROR" "/tmp/test_$t.log"; then
		echo "-> tests/$t.gd failed (code $code)"
		fail=1
	fi
done
exit $fail

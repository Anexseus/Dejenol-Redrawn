extends SceneTree
## Charm of Opening uden for kamp: kastet fra besværgelseslisten låser en magisk låst kiste op
## i stedet for at sige "kan kun bruges i kamp".
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var G = root.get_node("Game")
	var D = root.get_node("DB")
	D.SPELLS["test_opening"] = {"name": "Charm of Opening", "type": "unlock", "mp": 3, "level": 1}
	var c: Dictionary = {"name": "Tester", "mp": 10, "alive": true, "str": 10, "int": 10, "wis": 10,
		"guild": "", "level": 1, "ail": {}}
	for g in D.GUILD_ORDER:
		if String(D.GUILDS[g].get("caster", "")) != "":
			c["guild"] = g
			break
	var cs: String = G.caster_stat(c)
	if cs != "":
		c[cs] = 10
	G.party = [c]
	G.anti_magic = false
	var e := {"m": 0, "kind": "spell", "id": "test_opening"}
	G.depth = 0
	var t: String = G.cast_outside(e)
	_ok(not t.contains("combat") and not t.contains("kamp"), "i byen: ikke 'kun i kamp' (%s)" % t)
	_ok(int(c["mp"]) == 10, "i byen: ingen magi brugt")
	G.depth = 1
	G.pos = Vector2i(4, 8)
	var ch := {"kind": 1, "locked": true, "time": G.turn}
	G.chests[G.chest_key(1, G.pos)] = ch
	t = G.cast_outside(e)
	_ok(not bool(ch["locked"]), "kisten er låst op (%s)" % t)
	_ok(int(c["mp"]) == 7, "3 MP brugt (%d tilbage)" % int(c["mp"]))
	t = G.cast_outside(e)
	_ok(int(c["mp"]) == 7, "ulåst kiste: ingen magi brugt (%s)" % t)
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

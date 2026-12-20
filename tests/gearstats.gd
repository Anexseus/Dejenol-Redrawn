extends SceneTree
## "Equipment Counts for Item Stats": med indstillingen tæller båret udstyr med i tingenes
## evnekrav (fx tomes: Int og Wis 10); uden den kun de naturlige evner, som originalen.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var G = root.get_node("Game")
	var DBn = root.get_node("DB")
	var D = load("res://scripts/display.gd")
	D.load_settings()
	var was: bool = D.gear_stats
	DBn.ITEMS["t_tome"] = {"name": "Test Tome", "type": "misc", "itype": 25, "guilds": [], "use": 0,
		"req": {"int": 10, "wis": 10}, "mods": {"int": 1}, "special": 1}
	DBn.ITEMS["t_ring"] = {"name": "Test Ring", "type": "misc", "itype": 21, "guilds": [], "use": 0,
		"req": {}, "mods": {"int": 1, "wis": 2}}
	DBn.ITEMS["t_band"] = {"name": "Test Band", "type": "misc", "itype": 21, "guilds": [], "use": 0,
		"req": {"int": 10}, "mods": {"int": 1}}
	var c := {"name": "T", "race": "", "align": "good", "guild": "g_x", "level": 22,
		"int": 9, "wis": 10, "str": 16, "con": 10, "cha": 11, "dex": 11, "bag": ["t_tome"], "ring": "t_ring"}
	for s in DB.SLOTS:
		if not c.has(s):
			c[s] = ""
	D.gear_stats = false
	_ok(G.equip_problem(c, "t_tome") == "One or more stats are too low!", "fra: naturlig Int 9 kan ikke læse")
	D.gear_stats = true
	_ok(G.equip_problem(c, "t_tome") == "", "til: Int 9 + 1 fra ringen kan læse")
	c["ring"] = ""
	_ok(G.equip_problem(c, "t_tome") != "", "til: uden ringen stadig for lav")
	# En ting løfter ikke sig selv over sit eget krav.
	c["ring"] = "t_band"
	_ok(G.equip_problem(c, "t_band", "", "ring") != "", "til: tingen tæller ikke med til sit eget krav")
	_ok(G.equip_problem(c, "t_band", "ring") != "", "til: heller ikke når den tages på i samme plads")
	D.gear_stats = was
	DBn.ITEMS.erase("t_tome")
	DBn.ITEMS.erase("t_ring")
	DBn.ITEMS.erase("t_band")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

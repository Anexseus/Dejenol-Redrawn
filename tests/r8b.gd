extends SceneTree
## Monstre med besværgelsesskoler kaster nu i kamp.
var logs := []
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	Gm.rng.seed = 9
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats)
	a["max_hp"] = 50000; a["hp"] = 50000
	Gm.party = [a]; Gm.roster = {"Ann": a}
	var caster := ""
	for m in DBn.MONSTER_LIST:
		if int(m.get("sflags", 0)) > 0 and int(m.get("mtype", -1)) == 15:
			caster = String(m["name"]); break
	var Combat = load("res://scripts/combat.gd")
	var cb: Control = Combat.new()
	root.add_child(cb)
	cb.log_fn = func(t): logs.append(str(t))
	cb.refresh_fn = func(): pass
	cb.open_fn = func(_c): pass
	var before := 0
	for r in 30:
		cb.start(Gm.monsters_from_groups([["n:" + caster, 3]]), false, {})
		cb.hostile = true
		cb._monsters_turn()
		a["hp"] = 50000; a["alive"] = true
	var n := 0
	for l in logs:
		if "cast" in l.to_lower():
			n += 1
			if n <= 4: print("  ", l)
	print(caster, ": linjer med cast ", n, " af ", logs.size())
	quit()

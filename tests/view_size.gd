extends SceneTree
## Monsters as figures in the 3D corridor (own_art/monsters): idle, attack, hit and death.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _snap(n: String) -> void:
	await _wait(2)
	root.get_texture().get_image().save_png("/tmp/m3d_%s.png" % n)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}
	Gm.depth = 1
	var L: Dictionary = Levels.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	# an ordinary square without stairs and the like
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for t in 200:
		var q: Vector2i = Levels.random_floor(L, rng)
		if Levels.flags(L, q) == 0:
			Gm.pos = q
			break
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.current
	var sv: Control = d.sub.get_parent()
	await _wait(5)
	print("SIZE idle ", sv.size)
	Gm.place_chest(Gm.depth, Gm.pos, {"kind": 1, "cls": 1, "trap": 2, "traps": 4, "guess": -1, "inspected": [], "locked": true, "gold": 50, "level": 1, "glvl": 1, "mdex": 10, "drops": [], "droplvl": 1, "itemch": 0, "box3": 0, "depth": 1, "from": "Orc"})
	d._show_chest()
	await _wait(5)
	print("SIZE chest ", sv.size)
	var orc := -1
	for i in DBn.MONSTER_LIST.size():
		if String(DBn.MONSTER_LIST[i]["name"]) == "Orc": orc = i
	var m0: Dictionary = DBn.MONSTER_LIST[orc].duplicate(true)
	m0["alive"] = true; m0["grp"] = 0; m0["hp"] = 20; m0["engaged"] = true
	d._start_combat([m0], false)
	d.combat.paused = true
	await _wait(8)
	print("SIZE combat ", sv.size)
	d.combat.paused = false
	d.combat.set_mode(0, "none")
	if d.combat.timer: d.combat.timer.stop()
	await _wait(5)
	print("WARN ", d.idle_warn.visible, " hostile ", d.combat.hostile, " mode ", d.combat.mode_of(0), " vis ", d.combat.visible)
	await _snap("warn")
	quit()

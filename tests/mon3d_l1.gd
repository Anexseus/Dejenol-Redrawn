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
	var first := {}
	var names := ["Kobold", "Giant Owl", "Clean-Up", "Large Rat", "Slave Masher", "Hiksae", "Pseudo-Dragon", "Rowdy"]
	for i in DBn.MONSTER_LIST.size():
		var k := names.find(String(DBn.MONSTER_LIST[i]["name"]))
		if k >= 0: first[k] = i
	for batch in [[0, 1, 2, 3], [4, 5, 6, 7]]:
		var mons := []
		for g in batch.size():
			var m0: Dictionary = DBn.MONSTER_LIST[first[batch[g]]].duplicate(true)
			m0["alive"] = true; m0["grp"] = g; m0["hp"] = 20; m0["engaged"] = true
			mons.append(m0)
		d._start_combat(mons, false)
		var cb = d.combat
		cb.paused = true
		if cb.timer: cb.timer.stop()
		await _wait(12)
		print(batch, ": ", mons.map(func(m): return "%s(%d)" % [m["name"], int(m.get("msize", 2))]))
		await _snap("b%d" % batch[0])
		cb._end("win")
		await _wait(5)
	print("FÆRDIG")
	quit()

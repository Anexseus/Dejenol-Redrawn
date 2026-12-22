extends SceneTree
## Level 2-3 (Bestiary-55): all monsters on level 1-3 have a figure, and some are shown in 3D.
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
	var MS = load("res://scripts/monster_sprites_3d.gd")
	var d = main.current
	var mangler := []
	var egne := 0
	var nye := []
	for i in DBn.MONSTER_LIST.size():
		var m: Dictionary = DBn.MONSTER_LIST[i]
		var f := int(m.get("found0", 99))
		if f < 1 or f > 3: continue
		var art: String = MS.art_for(m)
		if art == "": mangler.append(String(m["name"]))
		elif art.begins_with("m"):
			egne += 1
			if f >= 2: nye.append(i)
		for an in ["idle", "attack", "hit", "death"]:
			if art != "" and MS.frames(art, an).size() == 0: print("  mangler ", an, " for ", m["name"])
	print("level 1-3: egne ", egne, " uden figur ", mangler)
	for batch in [nye.slice(0, 4), nye.slice(20, 24), nye.slice(40, 44)]:
		var mons := []
		for g in batch.size():
			var m0: Dictionary = DBn.MONSTER_LIST[batch[g]].duplicate(true)
			m0["alive"] = true; m0["grp"] = g; m0["hp"] = 20; m0["engaged"] = true
			mons.append(m0)
		d._start_combat(mons, false)
		var cb = d.combat
		cb.paused = true
		if cb.timer: cb.timer.stop()
		await _wait(12)
		print(mons.map(func(m): return "%s(m%d)" % [m["name"], int(m["ref"])]))
		await _snap("l23_%d" % batch[0])
		cb._end("win")
		await _wait(5)
	print("FÆRDIG")
	quit()

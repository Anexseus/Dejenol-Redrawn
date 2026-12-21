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
	var orc := -1; var troll := -1; var spider := -1
	for i in DBn.MONSTER_LIST.size():
		var nm := String(DBn.MONSTER_LIST[i]["name"])
		if nm == "Orc": orc = i
		if nm == "Troll": troll = i
		if nm == "Giant Spider": spider = i
	var mons := []
	var picks := [orc, troll, spider]
	for g in 3:
		for k in 2:
			var m0: Dictionary = DBn.MONSTER_LIST[picks[g]].duplicate(true)
			m0["alive"] = true; m0["grp"] = g; m0["hp"] = 20; m0["engaged"] = true
			mons.append(m0)
	print("mtyper: ", mons.map(func(m): return [m["name"], m.get("mtype"), m.get("msize")]))
	d._start_combat(mons, false)
	var cb = d.combat
	cb.paused = true
	if cb.timer: cb.timer.stop()
	await _wait(10)
	var m3: Node = null
	for c in d.rig.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("monster_sprites_3d.gd"):
			m3 = c
	print("figurer: ", m3._groups.size() if m3 else -1)
	await _snap("idle")
	cb.monster_acted.emit(0)
	await _wait(12)
	await _snap("attack")
	print("gruppe 0 anim: ", m3._groups[0]["anim"])
	mons[2]["hp"] = 5
	await _wait(3)
	print("gruppe 1 efter slag: ", m3._groups[1]["anim"])
	await _snap("hit")
	mons[0]["alive"] = false; mons[1]["alive"] = false
	await _wait(30)
	print("gruppe 0 efter død: ", m3._groups[0]["anim"], " frame ", m3._groups[0]["frame"])
	await _snap("death")
	var dead_spr: Node3D = m3._groups[0]["sprite"]
	var live_spr: Node3D = m3._groups[1]["sprite"]
	var p0 := dead_spr.global_position
	d._turn(1)
	await _wait(30)
	print("død i verden: ", dead_spr.get_parent() != m3, " flyttet: ", dead_spr.global_position.distance_to(p0) > 0.01, "  levende følger: ", live_spr.get_parent() == m3)
	await _snap("turned")
	# No pictures: hidden with the setting turned off
	load("res://scripts/display.gd").monsters3d = false
	await _wait(3)
	print("slået fra: ", m3._groups.size())
	load("res://scripts/display.gd").monsters3d = true
	cb._end("win")
	await _wait(5)
	print("efter kamp: ", m3._groups.size())
	print("FÆRDIG")
	quit()

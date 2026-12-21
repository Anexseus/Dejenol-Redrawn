extends SceneTree
## The type figure is only used where it fits; friendly monsters stand on the floor.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var M = load("res://scripts/monster_sprites_3d.gd")
	var with := 0
	var l1 := []
	for m in Gm.monster_table():
		if M.art_for(m) != "":
			with += 1
		if int(m.get("found0", 9)) == 1:
			l1.append("%s=%s" % [m["name"], M.art_for(m) if M.art_for(m) != "" else "-"])
	print("med figur: ", with, " af ", Gm.monster_table().size())
	print("level 1: ", ", ".join(l1))
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}
	Gm.depth = 1
	var L: Dictionary = Levels.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for t in 200:
		var q: Vector2i = Levels.random_floor(L, rng)
		if Levels.flags(L, q) == 0:
			Gm.pos = q
			break
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.current
	var kb: Dictionary = {}
	for m in DBn.MONSTER_LIST:
		if String(m["name"]) == "Kobold": kb = m
	var m3: Node = null
	for c in d.rig.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("monster_sprites_3d.gd"):
			m3 = c
	# fight 1: the kobold dies, and the fight ends
	var m1: Dictionary = kb.duplicate(true)
	m1["alive"] = true; m1["grp"] = 0; m1["hp"] = 5; m1["engaged"] = true
	d._start_combat([m1], false)
	var cb = d.combat
	cb.paused = true
	if cb.timer: cb.timer.stop()
	await _wait(8)
	m1["alive"] = false
	cb._end("win")
	await _wait(3)
	# fight 2 right after
	var m2: Dictionary = kb.duplicate(true)
	m2["alive"] = true; m2["grp"] = 0; m2["hp"] = 5; m2["engaged"] = true
	d._start_combat([m2], false)
	cb.paused = true
	if cb.timer: cb.timer.stop()
	await _wait(10)
	var st: Dictionary = m3._groups.get(0, {})
	var spr: Sprite3D = st.get("sprite")
	print("ny kamp: figur ", st.get("art"), " anim ", st.get("anim"), " synlig ", spr.visible if spr else false, " alfa ", spr.modulate.a if spr else -1.0, " følger ", spr.get_parent() == m3 if spr else false)
	root.get_texture().get_image().save_png("/tmp/fit_second.png")
	print("FÆRDIG")
	quit()

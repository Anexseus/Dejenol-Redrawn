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
	var fp: Dictionary = {}
	for m in DBn.MONSTER_LIST:
		if String(m["name"]) == "Footpad": fp = m
	var mons := []
	for k in 2:
		var m0: Dictionary = fp.duplicate(true)
		m0["alive"] = true; m0["grp"] = 0; m0["hp"] = 20; m0["engaged"] = false
		mons.append(m0)
	d._start_combat(mons, false)
	var cb = d.combat
	cb.paused = true
	if cb.timer: cb.timer.stop()
	await _wait(10)
	var m3: Node = null
	for c in d.rig.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("monster_sprites_3d.gd"):
			m3 = c
	var spr: Node3D = m3._groups[0]["sprite"]
	print("venlig: fastgjort ", spr.get_parent() != m3, " fødder y ", snappedf(spr.global_position.y, 0.01), " synlig ", spr.visible)
	root.get_texture().get_image().save_png("/tmp/fit_friendly.png")
	d._turn(1); await _wait(25)
	print("efter drej: synlig ", spr.visible)
	d._turn(1); await _wait(25)
	print("vendt om: synlig ", spr.visible)
	print("FÆRDIG")
	quit()

extends SceneTree
## F8 in the middle of a fight: the fight continues on the new screen with the same monsters and state.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e)
	await _wait(2)
	var u := InputEventKey.new()
	u.keycode = k
	root.push_input(u)
	await _wait(3)
	print("  fade layers right after: ", root.get_children().filter(func(c): return c is CanvasLayer).size())
	await _wait(37)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var MI = load("res://scripts/mordor_import.gd")
	var res: Dictionary = MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	a["hp"] = 999
	a["max_hp"] = 999
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	Dp.set_modern(true)
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(30)
	var d = main.current
	var gs: Array = [[Gm.def_id(DBn.MONSTER_LIST[0]), 2]]
	var mons: Array = Gm.monsters_from_groups(gs)
	mons[0]["engaged"] = true
	d._start_combat(mons, false)
	await _wait(10)
	d.combat.set_mode(0, "fight")
	mons[0]["hp"] = 1
	var ids = d.combat.monsters.map(func(m): return [m["name"], m["hp"], m["alive"]])
	var mons_ref: Array = d.combat.monsters
	print("before: modes ", d.combat.modes, " hostile ", d.combat.hostile, " fighting ", d.combat.fighting, " mons ", ids)
	for flip in 2:
		await _key(KEY_F8)
		var n = main.current
		print("after F8 #", flip + 1, ": modes ", n.combat.modes, " new node ", n != d, " modern ", Dp.modern, " in_combat ", n.in_combat,
			" visible ", n.combat.visible, " hostile ", n.combat.hostile, " fighting ", n.combat.fighting,
			" same mons ", is_same(n.combat.monsters, mons_ref),
			" timer ", not (n.combat.timer as Timer).is_stopped(), " overlay layers ", root.get_children().filter(func(c): return c is CanvasLayer).size())
		if flip == 0:
			await RenderingServer.frame_post_draw
			root.get_viewport().get_texture().get_image().save_png("/tmp/uicombat_classic.png")
		d = n
	await _wait(60)
	print("overlay gone ", root.get_children().filter(func(c): return c is CanvasLayer).size() == 0, " mons ", d.combat.monsters.map(func(m): return [m["name"], m["hp"], m["alive"]]))
	quit()

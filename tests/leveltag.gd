extends SceneTree
## Party Information shows Level / Pin / percent per character.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var MI = load("res://scripts/mordor_import.gd")
	var res: Dictionary = MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var ps := []
	for nm in ["Ann", "Bo", "Cid", "Dee"]:
		var c: Dictionary = Gm.create_character(nm, DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
		ps.append(c)
	ps[0]["xp"] = int(Gm.xp_for(ps[0], 1) * 0.4)
	ps[1]["xp"] = Gm.xp_for(ps[1], 1)
	ps[2]["xp"] = Gm.xp_for(ps[2], 2) - 1
	ps[3]["alive"] = false
	Gm.party = ps
	Gm.roster = {}
	for c in ps:
		Gm.roster[c["name"]] = c
	for c in ps:
		print(c["name"], " ", c["xp"], " ", Gm.level_tag(c))
	for scr in ["town", "dungeon"]:
		if scr == "dungeon":
			Gm.depth = 1
			var Lv = load("res://scripts/levels.gd")
			var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
			Gm.pos = L["up"][0]
		Gm.goto(scr, {})
		await _wait(30)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/leveltag_%s.png" % scr)
		print("shot ", scr)
	quit()

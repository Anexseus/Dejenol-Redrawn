extends SceneTree
## Level change: the 3D picture is hidden until it is drawn, and then shown.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var MI = load("res://scripts/mordor_import.gd")
	DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	var ok := true
	for lv in [1, 2, 1, 2]:
		Gm.depth = lv
		var L: Dictionary = load("res://scripts/levels.gd").get_level(lv, DBn.MAPS, Gm.level_seed(lv), DBn.MAX_DEPTH)
		Gm.pos = L["up"][0] if not L["up"].is_empty() else Vector2i(1, 1)
		Gm.goto("dungeon", {})
		await process_frame
		var d = main.get_child(main.get_child_count() - 1)
		var svc: SubViewportContainer = d.get("sub").get_parent()
		var seq := []
		for i in 12:
			seq.append(svc.modulate.a)
			await RenderingServer.frame_post_draw
		print("level ", lv, " alpha per frame: ", seq)
		if seq[0] != 0.0 or svc.modulate.a != 1.0:
			ok = false
	print("RESULT ", "PASS" if ok else "FAIL")
	quit()

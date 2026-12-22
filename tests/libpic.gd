extends SceneTree
## The Library: picture of the monster and a calmer background.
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
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	var t: Array = Gm.monster_table()
	for k in [5, 9, 30, 331, 332]:
		Gm.lib_file_companion(a, Gm.make_companion(Gm.monsters_from_groups([["r:%d" % k, 1]])[0], 20, 0))
	Gm.goto("guild", {})
	await _wait(8)
	var d = load("res://scripts/library_dialog.gd").open(main)
	await _wait(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/library.png")
	print("entries ", d.entries.size(), " pic ", d.pic.texture != null)
	print("PASS" if d.entries.size() > 0 and d.pic.texture != null else "FAIL")
	quit()

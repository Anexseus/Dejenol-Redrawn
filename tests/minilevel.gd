extends SceneTree
## Minimappet: pile til at skifte niveau.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var MI = load("res://scripts/mordor_import.gd")
	DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Gm.new_world()
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	Gm.mark_explored(2, Vector2i(3, 3))
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	_ok(d.mini_lbl.text == "Level 1", "viser niveau 1")
	d._mini_level(1)
	await _wait(2)
	_ok(int(d.automap.get("show_depth")) == 2 and d.mini_lbl.text == "Level 2", "▼ går til niveau 2")
	d._mini_level(1)
	_ok(int(d.automap.get("show_depth")) == 2, "ikke længere end der, hvor gruppen har været")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/minilevel.png")
	d._mini_level(-1)
	_ok(int(d.automap.get("show_depth")) == 0 and d.mini_lbl.text == "Level 1", "▲ tilbage til niveau 1")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

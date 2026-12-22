extends SceneTree
## Coordinates when the mouse is over the automap.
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
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	var am = d.automap
	# The mouse over the player's own square: the coordinates must be the same as in the Dungeon window.
	var g: Dictionary = am._grid
	var at: Vector2 = Vector2(g["origin"]) + (Vector2(Gm.pos) + Vector2(0.5, 0.5)) * float(g["cs"])
	var ev := InputEventMouseMotion.new()
	ev.position = at
	am._gui_input(ev)
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/maphover.png")
	var t: String = am.coord_text(am._hover)
	var head: String = d.facing_label.text
	print("hover ", am._hover, " text ", t, " header ", head)
	print("PASS" if am._hover == Gm.pos and head.begins_with(t) else "FAIL")
	quit()

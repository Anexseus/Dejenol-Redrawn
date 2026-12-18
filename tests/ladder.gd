extends SceneTree
## Moderne udseende: stiger og lemme i stedet for trapper (skærmbilleder).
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
	load("res://scripts/display.gd").set_modern(true)
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var dep := 2
	var L: Dictionary = Levels.get_level(dep, DBn.MAPS, Gm.level_seed(dep), DBn.MAX_DEPTH)
	var i := 0
	for kind in ["up", "down"]:
		var sp: Vector2i = L[kind][0]
		for f in 4:
			var back: Vector2i = sp - Gm.DIRS[f]
			if Levels.is_floor(L, back) and Levels.edge(L, back, f) == Levels.Edge.OPEN:
				for pos in [back, sp]:
					Gm.depth = dep; Gm.pos = pos; Gm.facing = f
					Gm.goto("dungeon", {})
					await _wait(12)
					root.get_texture().get_image().save_png("/tmp/lad_%d.png" % i)
					i += 1
				break
	print("FÆRDIG ", i)
	quit()

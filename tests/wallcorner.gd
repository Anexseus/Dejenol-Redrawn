extends SceneTree
## Udvendige væghjørner: ingen fremstående kant (skærmbilleder).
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
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var dep := 1
	var L: Dictionary = Levels.get_level(dep, DBn.MAPS, Gm.level_seed(dep), DBn.MAX_DEPTH)
	var shots := 0
	for y in L["h"]:
		for x in L["w"]:
			var p := Vector2i(x, y)
			if not Levels.is_floor(L, p) or Levels.flags(L, p) & ~0xFF != 0: continue
			for f in 4:
				var a: Vector2i = p + Gm.DIRS[f]
				if Levels.edge(L, p, f) != Levels.Edge.OPEN: continue
				# celle foran med åben side til venstre og væg på egen venstre side
				var lf := (f + 3) % 4
				var pl: Vector2i = p + Gm.DIRS[lf]
				var q: Vector2i = a + Gm.DIRS[lf]
				if Levels.is_floor(L, pl) and Levels.is_floor(L, q) and Levels.edge(L, p, lf) == Levels.Edge.OPEN \
						and Levels.edge(L, a, lf) == Levels.Edge.WALL and Levels.edge(L, pl, f) == Levels.Edge.WALL:
					Gm.depth = dep; Gm.pos = p; Gm.facing = f
					Gm.goto("dungeon", {})
					await _wait(12)
					root.get_texture().get_image().save_png("/tmp/wc_%d.png" % shots)
					shots += 1
					if shots >= 3:
						print("FÆRDIG")
						quit()
						return
	print("FÆRDIG")
	quit()

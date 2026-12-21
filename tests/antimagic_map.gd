extends SceneTree
## Anti-magic and extinguish squares go on the automap when you step on them.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _snap(n: String) -> void:
	await _wait(2)
	root.get_texture().get_image().save_png("/tmp/m3d_%s.png" % n)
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
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	for dep in range(1, 16):
		var L: Dictionary = Levels.get_level(dep, DBn.MAPS, Gm.level_seed(dep), DBn.MAX_DEPTH)
		for y in L["h"]:
			for x in L["w"]:
				var p := Vector2i(x, y)
				if Levels.flags(L, p) & Levels.ANTI_MAGIC and Levels.is_floor(L, p):
					Gm.depth = dep; Gm.pos = p; Gm.explored = {}
					Gm.goto("dungeon", {}); await _wait(10)
					var d = main.current
					var before: int = Gm.noted_features(dep, p)
					d._terrain(Levels.flags(L, p)); await _wait(3)
					print("level ", dep, " ", p, " før ", before & Levels.ANTI_MAGIC, " efter ", Gm.noted_features(dep, p) & Levels.ANTI_MAGIC)
					for f in 4:
						var q: Vector2i = p + Gm.DIRS[f]
						if Levels._inside(L, q) and Levels.is_floor(L, q) and Levels.edge(L, p, f) == Levels.Edge.OPEN:
							Gm.mark_explored(dep, p); Gm.pos = q; break
					d._redraw_maps(); await _wait(3)
					await _snap("antimagic")
					print("FÆRDIG"); quit(); return
	print("intet antimagi-felt"); quit()

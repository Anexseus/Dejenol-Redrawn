extends SceneTree
## Our own dungeon textures: variants and doors in 3D.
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
	for dep in [1, 4, 7, 10, 13]:
		await _shot(DBn, Gm, main, dep)
	print("FÆRDIG")
	quit()

func _shot(DBn, Gm, main, dep: int) -> void:
	var L: Dictionary = Levels.get_level(dep, DBn.MAPS, Gm.level_seed(dep), DBn.MAX_DEPTH)
	var shots := 0
	for y in L["h"]:
		for x in L["w"]:
			var p := Vector2i(x, y)
			if not Levels.is_floor(L, p) or Levels.flags(L, p) != 0: continue
			for f in 4:
				var ahead: Vector2i = p + Gm.DIRS[f]
				if Levels.edge(L, p, f) == Levels.Edge.OPEN and Levels._inside(L, ahead) and Levels.edge(L, ahead, f) == Levels.Edge.DOOR:
					Gm.depth = dep; Gm.pos = p; Gm.facing = f
					Gm.goto("dungeon", {})
					await _wait(10)
					await _wait(2)
					root.get_texture().get_image().save_png("/tmp/dth_d%d.png" % dep)
					return
					shots += 1
					if shots >= 3:
						var mi_count := 0
						for c in main.current.world.get_children():
							if c is MeshInstance3D and c.mesh is ArrayMesh:
								mi_count = maxi(mi_count, c.mesh.get_surface_count())
						print("SURFACES ", mi_count)
						print("FÆRDIG")
						quit()
						return
					break
	print("FÆRDIG")
	quit()

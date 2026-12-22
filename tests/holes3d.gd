extends SceneTree
## Holes in the floor (pit and chute) are shown in 3D when they are known.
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
	var Disp = root.get_node_or_null("Display")
	for kind in [["pit", 1 << 11], ["chute", 1 << 21]]:
		var found := false
		for dep in range(1, 16):
			var L: Dictionary = Levels.get_level(dep, DBn.MAPS, Gm.level_seed(dep), DBn.MAX_DEPTH)
			for y in L["h"]:
				for x in L["w"]:
					var p := Vector2i(x, y)
					if not (Levels.flags(L, p) & kind[1]): continue
					for f in 4:
						var back: Vector2i = p - Gm.DIRS[f]
						if Levels._inside(L, back) and Levels.is_floor(L, back) and Levels.flags(L, back) == 0 and Levels.edge(L, back, f) == Levels.Edge.OPEN:
							Gm.depth = dep; Gm.pos = back; Gm.facing = f
							Gm.explored = {}
							Gm.goto("dungeon", {})
							await _wait(10)
							var d = main.current
							var n0 := _holes(d)
							await _snap(kind[0] + "_ukendt")
							Gm.note_feature(dep, p, kind[1])
							d._update_surfaces()
							await _wait(3)
							print(kind[0], " level ", dep, " ", p, " før ", n0, " efter ", _holes(d))
							await _snap(kind[0] + "_kendt")
							found = true
							break
					if found: break
				if found: break
			if found: break
	print("FÆRDIG")
	quit()
func _holes(d) -> int:
	var n := 0
	for c in d.world.get_children():
		if c.has_meta("hole"): n += 1
	return n

extends SceneTree
## Anti-magic particles in 3D are only shown when the square is discovered with perception.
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
	var L: Dictionary = Levels.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	for y in L["h"]:
		for x in L["w"]:
			var p := Vector2i(x, y)
			if Levels.flags(L, p) & Levels.ANTI_MAGIC and Levels.is_floor(L, p):
				Gm.depth = 1; Gm.pos = p; Gm.explored = {}
				Gm.goto("dungeon", {}); await _wait(10)
				var d = main.current
				Gm.mark_explored(1, p); d._update_surfaces(); await _wait(2)
				print("uopdaget: partikler ", d._sparkles.size())
				Gm.note_feature(1, p, Levels.ANTI_MAGIC); d._update_surfaces(); await _wait(2)
				print("opdaget: partikler ", d._sparkles.size())
				print("FÆRDIG"); quit(); return
	quit()

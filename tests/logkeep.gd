extends SceneTree
## Beskederne overlever et niveauskift.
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
	Gm.goto("dungeon", {"arrive": true, "from_town": true, "msg": "first"})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	d.msg("HELLO-MARK")
	d._go_down()
	await _wait(15)
	var d2 = main.get_child(main.get_child_count() - 1)
	var t2: String = d2.log_label.get_parsed_text()
	print("after down: has mark=", t2.contains("HELLO-MARK"), " depth=", Gm.depth, " controls x", t2.count("W/S"))
	Gm.depth = 1
	Gm.goto("dungeon", {"arrive": true, "from_town": true, "msg": "again"})
	await _wait(10)
	var d3 = main.get_child(main.get_child_count() - 1)
	var t3: String = d3.log_label.get_parsed_text()
	print("from town: has mark=", t3.contains("HELLO-MARK"))
	print("PASS" if t2.contains("HELLO-MARK") and not t3.contains("HELLO-MARK") and t2.count("W/S") == 1 else "FAIL")
	quit()

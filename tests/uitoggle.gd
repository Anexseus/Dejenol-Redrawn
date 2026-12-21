extends SceneTree
## F8 switches Modern UI in town and in the dungeon; the dungeon is redrawn in the same place with the messages.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e)
	await _wait(2)
	var u := InputEventKey.new()
	u.keycode = k
	u.pressed = false
	root.push_input(u)
	await _wait(20)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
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
	Dp.set_modern(true)
	Gm.goto("town", {})
	await _wait(20)
	print("town modern ", Dp.modern)
	await _key(KEY_F8)
	print("town after F8 ", Dp.modern, " screen ", main.current.name if main.current else "?")
	root.get_viewport().get_texture().get_image().save_png("/tmp/ui_town_old.png")
	await _key(KEY_F8)
	print("town after 2nd F8 ", Dp.modern)
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(30)
	var d = main.current
	d.msg("TESTBESKED")
	var p0 = Gm.pos
	var f0 = Gm.facing
	await _key(KEY_F8)
	d = main.current
	await _wait(30)
	print("dungeon after F8 ", Dp.modern, " same pos ", Gm.pos == p0, " facing ", Gm.facing == f0, " log kept ", d.log_label.get_parsed_text().contains("TESTBESKED"), " ladders ", d._ladders)
	root.get_viewport().get_texture().get_image().save_png("/tmp/ui_dungeon_old.png")
	d.in_combat = true
	var m0: bool = Dp.modern
	await _key(KEY_F8)
	await _key(KEY_F8)
	print("in combat 2x: pending ", d._ui_pending, " modern unchanged ", Dp.modern == m0)
	await _key(KEY_F8)
	print("in combat: pending ", d._ui_pending, " modern unchanged ", Dp.modern == m0, " same node ", main.current == d)
	print("log tail: ", d.log_label.get_parsed_text().right(120).replace("\n", " | "))
	d.in_combat = false
	d._on_combat_finished("flee")
	await _wait(30)
	print("after combat: new node ", main.current != d, " ladders ", main.current._ladders)
	quit()

extends SceneTree
## Item Icons in Classic: switching it in Game Options redraws the town's Items list right away.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var MP = load("res://scripts/mordor_pics.gd")
	var MI = load("res://scripts/mordor_import.gd")
	if DirAccess.dir_exists_absolute("/mnt/user-data/uploads/Mordor/mordor"):
		DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Christian", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var ids = DBn.ITEMS.keys()
	print("items ", ids.size())
	a["bag"] = [ids[1], ids[ids.size()/3], ids[ids.size()/2], ids[ids.size()-2]]
	Gm.party = [a]
	Gm.roster = {"Christian": a}
	print("m2_state '", MP.m2_state(), "' use_own ", MP.use_own(), " icon ", MP.item_icon(String(ids[1])))
	Dp.set_modern(false)
	Dp.set_classic_icons(true)
	print("item_icons ", Dp.item_icons())
	Dp.set_classic_icons(false)
	Gm.goto("town", {})
	await _wait(20)
	var t = main.current
	print("before: icon row1 ", t.sheets.item_list.get_item_icon(1))
	t.open_options()
	await _wait(5)
	var od = null
	for ch in t.get_children():
		if ch.has_method("_redraw_lists"):
			od = ch
	Dp.set_classic_icons(true)
	od._redraw_lists()
	await _wait(5)
	print("after toggle: icon row1 ", t.sheets.item_list.get_item_icon(1), " same town ", main.current == t)
	quit()

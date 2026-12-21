extends SceneTree
## The store: the selected row has a visible background; Identify, Realign & Sell is empty until you pick.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var MI = load("res://scripts/mordor_import.gd")
	if DirAccess.dir_exists_absolute("/mnt/user-data/uploads/Mordor/mordor/DATA"):
		DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Christian", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var ids = DBn.ITEMS.keys()
	a["bag"] = [ids[1], ids[ids.size()/3], ids[ids.size()/2]]
	Gm.party = [a]
	Gm.roster = {"Christian": a}
	for m in [true, false]:
		Dp.set_modern(m)
		Gm.goto("town", {})
		await _wait(15)
		Gm.goto("shop", {})
		await _wait(15)
		var s = main.current._popup
		print("modern ", m, ": sell selected ", s.sell_opt.selected, " id '", s._sel_sell(), "' value '", s.value_field.text, "'")
		var items = s._shop_items()
		s._pick_buy(items[3], "")
		await _wait(10)
		root.get_viewport().get_texture().get_image().save_png("/tmp/shopsel_%s.png" % ("modern" if m else "classic"))
		s.sell_opt.select(1)
		s.sell_opt.item_selected.emit(1)
		await _wait(3)
		print("  after pick: id '", s._sel_sell(), "' value '", s.value_field.text, "'")
	quit()

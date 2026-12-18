extends SceneTree
## Klassisk: ingen ikoner i genstandslisten, medmindre "Item Icons in Classic" er slået til.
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
	var res: Dictionary = MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	a["bag"] = [DBn.ITEMS.keys()[3], DBn.ITEMS.keys()[5]]
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	var out := []
	for cfg in [[true, false], [false, false], [false, true]]:
		Dp.set_modern(cfg[0])
		Dp.set_classic_icons(cfg[1])
		Gm.goto("town", {})
		await _wait(15)
		var sh = main.current.sheets
		var n := 0
		for i in sh.item_list.item_count:
			if sh.item_list.get_item_icon(i) != null:
				n += 1
		out.append(n)
		print("modern ", cfg[0], " classic_icons ", cfg[1], " icons ", n, " of ", sh.item_list.item_count)
	print("PASS" if out[0] > 0 and out[1] == 0 and out[2] > 0 else "FAIL")
	Dp.set_classic_icons(false)
	Dp.set_modern(true)
	quit()

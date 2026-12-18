extends SceneTree
## Items-listen hopper ikke til toppen ved opdatering, og en brugt eliksir mister en ladning.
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
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	var pid := ""
	var n := 0
	for id in DBn.ITEMS:
		if String(DBn.ITEMS[id]["name"]) == "Potion of Healing":
			pid = id
		elif n < 25 and Gm.full_charges(id) <= 0:
			Gm.add_charges(a, id, 0, 3)
			a["bag"].append(id)
			n += 1
	Gm.add_charges(a, pid, Gm.full_charges(pid), 3)
	a["bag"].append(pid)
	a["hp"] = 3
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	var sh = d.sheets
	var sb: VScrollBar = sh.item_list.get_v_scroll_bar()
	sb.value = sb.max_value
	await _wait(2)
	var v0: float = sb.value
	sh.refresh()
	d._refresh_party()
	sh.refresh()
	await _wait(4)
	var v1: float = sh.item_list.get_v_scroll_bar().value
	print("scroll before ", v0, " after refreshes ", v1)
	# Brug eliksiren (sidste række) som med Use-knappen.
	var row: int = sh.item_rows.size() - 1
	sh.item_list.select(row)
	sh._item_use()
	await _wait(6)
	var v2: float = sh.item_list.get_v_scroll_bar().value
	var ch: int = Gm.charges_at(a, a["bag"].find(pid))
	print("after use: scroll ", v2, " charges ", ch, " hp ", a["hp"])
	print("PASS" if v0 > 0 and absf(v1 - v0) < 1 and absf(v2 - v0) < 40 and ch == Gm.full_charges(pid) - 1 else "FAIL")
	quit()

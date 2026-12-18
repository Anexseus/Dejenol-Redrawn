extends SceneTree
## Info for et våben viser skade, pris, niveau og sammenligning med det, man har på.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	DBn.apply_mordor(MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], "warrior" if DBn.GUILDS.has("warrior") else Gm.start_guild(), stats, "good")
	var bronze := ""; var iron := ""
	for id in DBn.ITEMS:
		var it: Dictionary = DBn.ITEMS[id]
		if it.get("variant", false): continue
		if it["name"] == "Bronze Sword": bronze = id
		if it["name"] == "Iron Sword": iron = id
	a["weapon"] = bronze
	a["bag"].append(iron)
	Gm.party = [a]; Gm.roster = {"Ann": a}; Gm.active = 0
	for lang in ["en", "da"]:
		Lang.set_language(lang)
		Gm.goto("town", {}); await _wait(10)
		var t = main.current
		t.sheets.show_item(iron, true, 3); await _wait(4)
		var pw: Control = t.sheets.char_box
		var r := pw.get_global_rect()
		root.get_texture().get_image().get_region(Rect2i(Vector2i(0, 0), Vector2i(420, 720))).save_png("/tmp/info_%s.png" % lang)
	Lang.set_language("en")
	print("FÆRDIG")
	quit()

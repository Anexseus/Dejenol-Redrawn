extends SceneTree
## The manual: opens in the main menu, town and the dungeon; search and tables.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _find(n: Node) -> Node:
	for c in n.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("manual_dialog.gd"):
			return c
		var r := _find(c)
		if r != null:
			return r
	return null
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	root.get_texture().get_image().save_png("/tmp/man_title.png")
	for lang in ["da", "en"]:
		Lang.language = lang
		var scr = main.get_child(main.get_child_count() - 1)
		var md = load("res://scripts/manual_dialog.gd").open(scr)
		await _wait(5)
		print(lang, " emner: ", md.topics.size(), " | ", ", ".join(md.topics.map(func(t): return t["title"])))
		md.search.text = "kiste" if lang == "da" else "chest"
		md._filter()
		print("  søgning: ", md.hits_label.text)
		await _wait(5)
		root.get_texture().get_image().save_png("/tmp/man_%s_search.png" % lang)
		md.show_topic_named("Karakterer" if lang == "da" else "Characters")
		await _wait(5)
		md.text.scroll_to_line(md.text.get_line_count() - 1)
		await _wait(3)
		root.get_texture().get_image().save_png("/tmp/man_%s_races.png" % lang)
		print("  pause mens åben: ", paused)
		md.close()
		await _wait(3)
		print("  pause efter luk: ", paused)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}
	Gm.goto("town", {})
	await _wait(10)
	var town = main.get_child(main.get_child_count() - 1)
	var found := false
	for b in town.find_children("*", "Button", true, false):
		if (b as Button).text == "Manual":
			(b as Button).pressed.emit(); found = true; break
	await _wait(5)
	print("by: knap ", found, " åben ", _find(root) != null)
	_find(root).show_topic_named("Gilder")
	await _wait(5)
	root.get_texture().get_image().save_png("/tmp/man_town.png")
	_find(root).close()
	Gm.depth = 1
	var L: Dictionary = Levels.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(10)
	var dn = main.get_child(main.get_child_count() - 1)
	found = false
	for b in dn.find_children("*", "Button", true, false):
		if (b as Button).text == "Manual":
			(b as Button).pressed.emit(); found = true; break
	await _wait(5)
	print("dybet: knap ", found, " åben ", _find(root) != null)
	root.get_texture().get_image().save_png("/tmp/man_dungeon.png")
	quit()

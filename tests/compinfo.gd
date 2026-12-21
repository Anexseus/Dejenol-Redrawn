extends SceneTree
## Info window for a companion: screenshot + check of release.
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
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	var t: Array = Gm.monster_table()
	var ref := 0
	for k in t.size():
		if String(t[k]["name"]) == "Scavenger":
			ref = k
	var m1: Dictionary = Gm.make_companion(Gm.monsters_from_groups([["r:%d" % ref, 1]])[0], 20, 0)
	var m2: Dictionary = Gm.make_companion(Gm.monsters_from_groups([["r:5", 1]])[0], 20, 2)
	a["companions"] = [m1, m2]
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	var sh = null
	for p in d.get_property_list():
		var v = d.get(p["name"])
		if v is Object and v != null and v.get_script() != null and v.get_script().get_global_name() == "Sheets":
			sh = v
	if sh == null:
		print("FAIL no sheets"); quit(1); return
	sh._set_otab("comp")
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/complist.png")
	var row: Control = null
	for n in sh.obj_box.get_children():
		if n is HBoxContainer:
			row = n
			break
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	row.gui_input.emit(ev)
	await _wait(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/compinfo.png")
	var ok: bool = is_instance_valid(sh.comp_win) and sh.comp_win.is_inside_tree()
	print("window shown: ", ok, " size=", sh.comp_win.size, " parent=", sh.comp_win.get_parent().name, " corner=", root.get_texture().get_image().get_pixel(5, 710))
	# Release needs two clicks.
	var rel: Button = null
	for n in sh.comp_win.find_children("*", "Button", true, false):
		if n.text == "Release":
			rel = n
	rel.pressed.emit()
	print("after 1 click: ", a["companions"].size(), " text=", rel.text)
	rel.pressed.emit()
	await _wait(3)
	print("after 2 clicks: ", a["companions"].size(), " win=", is_instance_valid(sh.comp_win))
	sh.show_companion(a, m2)
	await _wait(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/compinfo2.png")
	var pass_: bool = ok and a["companions"].size() == 1 and a["companions"][0] == m2
	print("PASS" if pass_ else "FAIL")
	quit()

extends SceneTree
## Join offer: green message with a black outline in the 3D view.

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
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 18, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	var mons: Array = []
	for t in 50:
		var groups: Array = Gm.room_monsters(1, 1 + t % 5, 0, -1, -1, false)
		mons = Gm.monsters_from_groups(groups)
		if not mons.is_empty():
			break
	mons[0]["engaged"] = false
	d.call("_start_combat", mons, false)
	await _wait(5)
	var combat = d.get("combat")
	combat.set("hostile", false)
	combat.set("join_offer", [0])
	combat.set("join_name", String(mons[0]["name"]))
	await _wait(10)
	var jn: Label = d.get("join_note")
	var ok := jn != null and jn.visible and jn.text.find(String(mons[0]["name"])) >= 0
	print("JOIN visible=", jn.visible, " text=", jn.text.replace("\n", " | "), " color=", jn.get_theme_color("font_color"), " outline=", jn.get_theme_color("font_outline_color"), " size=", jn.get_theme_constant("outline_size"))
	root.get_texture().get_image().save_png("/tmp/join.png")
	combat.call("accept_join")
	await _wait(5)
	print("after accept visible=", jn.visible)
	ok = ok and not jn.visible
	print("RESULT ", "PASS" if ok else "FAIL")
	quit()

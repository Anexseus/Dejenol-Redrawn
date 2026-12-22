extends SceneTree
## Confinement: one scroll bar, a dead companion cannot be sold, the buttons are not cut off.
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
	var m1: Dictionary = Gm.make_companion(Gm.monsters_from_groups([["r:5", 1]])[0], 20, 1)
	var m2: Dictionary = Gm.make_companion(Gm.monsters_from_groups([["r:9", 1]])[0], 20, 1)
	m1["hp"] = 0
	a["companions"] = [m1, m2]
	a["gold"] = 999999
	Gm.goto("confine", {})
	await _wait(10)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/confine.png")
	var scr = main.get_child(main.get_child_count() - 1)
	var bars := 0
	for sc in scr.find_children("*", "ScrollContainer", true, false):
		if (sc as ScrollContainer).get_v_scroll_bar().visible:
			bars += 1
	var sell_dead_disabled := false
	var cut := false
	var win_r: Rect2 = scr.win.get_global_rect()
	for b in scr.find_children("*", "Button", true, false):
		if String(b.text).begins_with("Sell") and b.disabled:
			sell_dead_disabled = true
		if b.is_visible_in_tree() and b.get_global_rect().end.x > win_r.end.x:
			cut = true
	print("bars=", bars, " dead sell disabled=", sell_dead_disabled, " cut=", cut)
	scr._sell(0)
	print("after sell attempt: ", a["companions"].size())
	print("PASS" if bars <= 1 and sell_dead_disabled and not cut and a["companions"].size() == 2 else "FAIL")
	quit()

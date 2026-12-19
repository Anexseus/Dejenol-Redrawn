extends SceneTree
## Butikken: ▲/▼ ved ting, der er bedre/dårligere end det, karakteren har på, og "Vs."-linjen.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var MI = load("res://scripts/mordor_import.gd")
	DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 18, "int": 16, "wis": 16, "con": 18, "cha": 15, "dex": 18}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	Gm.goto("town", {})
	await _wait(10)
	Gm.goto("shop", {})
	await _wait(10)
	var s = main.current._popup
	var shown := 0
	var weapon := ""
	for id in s._shop_items():
		var cmp: Dictionary = Gm.compare_item(a, id)
		if bool(cmp.get("ok", false)) and Gm.usable_by(a, id):
			shown += 1
			if weapon == "" and String(cmp["slot"]) == "weapon" and int(cmp["da"]) > 0:
				weapon = id
	_ok(shown > 0, "%d ting kan sammenlignes" % shown)
	_ok(weapon != "", "et våben er bedre end ingenting: " + weapon)
	s._pick_buy(weapon, "")
	await _wait(3)
	_ok(s.buy_cmp.text.begins_with("Att +"), "Vs.-linjen: " + s.buy_cmp.text)
	# Med våbnet på er det samme våben "=".
	a["weapon"] = weapon
	var same: Dictionary = Gm.compare_item(a, weapon)
	_ok(int(same["da"]) == 0 and int(same["dd"]) == 0, "samme ting giver 0/0")
	_ok(s.cmp_mark(3, 0)[0] == "+" and s.cmp_mark(-2, 0)[0] == "−" and s.cmp_mark(2, -1)[0] == "±", "tegnene")
	a["weapon"] = ""
	s._fill_buy()
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/shopcmp.png")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

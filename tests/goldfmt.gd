extends SceneTree
## Gold amounts with a dot for thousands in the bank and in the gold line.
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
	Gm.gold = 2500
	Gm.bank_gold = 1463936
	for scr in ["bank", "temple"]:
		Gm.goto(scr, {})
		await _wait(8)
		var s = main.get_child(main.get_child_count() - 1)
		var txt := []
		for l in s.find_children("*", "Label", true, false):
			if "." in l.text and ("old" in l.text or "uld" in l.text or "Bank" in l.text):
				txt.append(l.text)
		for b in s.find_children("*", "Button", true, false):
			if "gold" in b.text:
				txt.append(b.text)
		print(scr, ": ", txt)
		if scr == "bank":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/bank.png")
	for p in ["res://scripts/screens/temple.gd", "res://scripts/screens/town.gd", "res://scripts/sheets.gd", "res://scripts/combat.gd", "res://scripts/screens/dungeon.gd"]:
		print(p, " ok ", load(p).can_instantiate())
	print(Gm.fmt(1463936), " ", Gm.fmt(999), " ", Gm.fmt(1000))
	quit()

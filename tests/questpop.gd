extends SceneTree
## New quest after Make Level: its own QUEST popup after MAKE LEVEL.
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
	Gm.goto("guild", {})
	await _wait(8)
	var scr = main.get_child(main.get_child_count() - 1)
	for t in 60:
		a["level"] = 8
		a["quest"] = {}
		a["xp"] = Gm.xp_for(a, 8)
		a["gold"] = 10000000
		for d in scr.find_children("*", "AcceptDialog", true, false):
			d.queue_free()
		await _wait(2)
		scr._make_level()
		await _wait(2)
		if Gm.quest_text(a) != "":
			break
	print("quest ", Gm.quest_text(a), " level ", a["level"])
	var titles := []
	for i in 6:
		var ds = scr.find_children("*", "AcceptDialog", true, false).filter(func(d): return d.visible and not d.is_queued_for_deletion())
		if ds.is_empty():
			break
		titles.append(ds[0].title)
		if ds[0].title == "QUEST":
			print(ds[0].dialog_text)
			await _wait(2)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("/tmp/questpop.png")
		ds[0].confirmed.emit()
		await _wait(3)
	print("titles ", titles)
	print("PASS" if titles.has("QUEST") else "FAIL")
	quit()

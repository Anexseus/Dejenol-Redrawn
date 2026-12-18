extends SceneTree
## Guilds: et klik på en guild besøger den; ingen Visit-knap.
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
	var before: String = scr.visited
	var target := 0 if scr.listed[0] != before else 1
	scr.guild_list.select(target)
	scr.guild_list.item_selected.emit(target)
	await _wait(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/guild.png")
	var has_visit := false
	for b in scr.find_children("*", "Button", true, false):
		if String(b.text) == "Visit":
			has_visit = true
	var sel: Array = scr.guild_list.get_selected_items()
	print("before ", before, " now ", scr.visited, " visit button ", has_visit, " selected ", sel)
	print("PASS" if scr.visited == scr.listed[target] and not has_visit and sel == [target] else "FAIL")
	quit()

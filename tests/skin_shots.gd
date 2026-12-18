extends SceneTree
## Skærmbilleder af fantasy-brugerfladen.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _shot(n: String) -> void:
	await _wait(3)
	root.get_texture().get_image().save_png("/tmp/skin_%s.png" % n)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(8)
	print("SKINNED ", load("res://scripts/ui.gd").skinned)
	await _shot("title")
	var t = main.current
	t._show_options(); await _shot("options")
	if t.has_method("_close"): t._close()
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}; Gm.active = 0
	Gm.goto("town", {}); await _wait(10); await _shot("town")
	for p in ["shop", "guild", "bank"]:
		Gm.goto(p, {}); await _wait(15); await _shot(p)
	Gm.goto("dungeon", {}); await _wait(20); await _shot("dungeon")
	var dlg := ConfirmationDialog.new()
	dlg.title = "Drop"
	dlg.dialog_text = "Drop Tome?\nIt will be gone for good."
	main.add_child(dlg); dlg.popup_centered(); await _shot("dialog")
	quit()

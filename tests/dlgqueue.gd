extends SceneTree
## To dialoger på én gang: den anden venter, til den første er lukket (ingen
## "parent window already has another exclusive child").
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
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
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
	d._ask_exit()
	var first: Window = null
	for ch in d.get_children():
		if ch is ConfirmationDialog:
			first = ch
	var second := AcceptDialog.new()
	second.dialog_text = "Second"
	d.add_child(second)
	var UIs = load("res://scripts/ui.gd")
	UIs.popup_dialog(second)
	var third := AcceptDialog.new()
	third.dialog_text = "Third"
	d.add_child(third)
	UIs.popup_dialog(third)
	await _wait(3)
	_ok(first != null and first.visible, "første dialog er åben")
	_ok(not second.visible and not third.visible, "de andre venter")
	first.hide()
	first.queue_free()
	await _wait(3)
	_ok(second.visible and not third.visible, "nummer to vises, når den første lukkes")
	second.hide()
	await _wait(3)
	_ok(third.visible, "nummer tre vises bagefter")
	third.hide()
	await _wait(2)
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

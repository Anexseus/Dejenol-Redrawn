extends SceneTree
## The Give to button by Equip/Use/Drop/Info.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed; e.position = pos; e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)
var _last := Vector2.ZERO
func _move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = pos - _last; _last = pos
	e.position = pos; e.global_position = pos; e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)
func _drag(from0: Vector2, to0: Vector2) -> void:
	var from: Vector2 = root.get_final_transform() * from0
	var to: Vector2 = root.get_final_transform() * to0
	_move(from); await _wait(2)
	_mouse(from, true); await _wait(2)
	print("  under musen: ", root.gui_get_hovered_control(), " fokus ", root.gui_get_focus_owner())
	for t in 12:
		_move(from.lerp(to, (t + 1) / 12.0)); await _wait(1)
		if t == 3: print("  trækker: ", root.gui_is_dragging())
	await _wait(2)
	_mouse(to, false); await _wait(4)
func _run() -> void:
	Input.use_accumulated_input = false
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var b: Dictionary = Gm.create_character("Bo", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var ids := []
	for id in DBn.ITEMS:
		if DBn.ITEMS[id].get("mordor", false) and Gm.base_of(id) == id and int(DBn.ITEMS[id].get("price", 0)) > 50 and ids.size() < 3:
			ids.append(id)
	for id in ids:
		Gm.add_charges(a, id, Gm.full_charges(id), 3)
		a["bag"].append(id)
	Gm.party = [a, b]; Gm.roster = {"Ann": a, "Bo": b}; Gm.active = 0
	Gm.goto("town", {})
	await _wait(10)
	var town = main.current
	town.sheets._set_otab("items")
	await _wait(3)
	var il: ItemList = town.sheets.item_list
	var gbt: Button = null
	for n in root.find_children("*", "Button", true, false):
		if n.get_meta("cmd", "") == "Give to": gbt = n
	print("knap: ", gbt != null and gbt.is_visible_in_tree())
	il.select(il.item_count - 1)
	var before := [a["bag"].size(), b["bag"].size()]
	gbt.pressed.emit()
	await _wait(3)
	var pm: PopupMenu = il.get_node_or_null("give_btn")
	print("menu: ", pm != null, " ", pm.get_item_text(0) if pm else "")
	root.get_texture().get_image().save_png("/tmp/givebtn.png")
	pm.id_pressed.emit(0)
	await _wait(3)
	print("Ann ", before[0], "->", a["bag"].size(), "  Bo ", before[1], "->", b["bag"].size())
	quit()

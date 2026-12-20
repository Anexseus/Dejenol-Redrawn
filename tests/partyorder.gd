extends SceneTree
## Træk en karakters navn i Party Information for at ændre gruppens rækkefølge.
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
func _names(Gm) -> String:
	return ",".join(Gm.party.map(func(c): return String(c["name"])))
func _btn(nm: String) -> Button:
	for n in root.find_children("*", "Button", true, false):
		if n is Button and n.text == nm and n.is_visible_in_tree() and n.flat:
			return n
	return null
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
	var cs := []
	for nm in ["Ann", "Bo", "Cy"]:
		cs.append(Gm.create_character(nm, DBn.RACES.keys()[0], Gm.start_guild(), stats, "good"))
	Gm.party = cs.duplicate(); Gm.roster = {"Ann": cs[0], "Bo": cs[1], "Cy": cs[2]}; Gm.active = 1
	var ok := true
	for scr in ["town", "dungeon"]:
		Gm.party = cs.duplicate(); Gm.active = 1
		Gm.goto(scr, {})
		await _wait(15)
		var a := _btn("Ann"); var c := _btn("Cy")
		if a == null or c == null:
			print("FAIL ", scr, ": navneknapper ikke fundet"); ok = false; continue
		var inv: Transform2D = root.get_final_transform().affine_inverse()
		await _drag(a.get_global_rect().get_center(), c.get_global_rect().get_center())
		var got := _names(Gm)
		var act := String(Gm.active_char()["name"])
		print(scr, ": ", got, " valgt ", act)
		if got != "Bo,Cy,Ann" or act != "Bo":
			ok = false
		await _wait(5)
		c = _btn("Cy")
		await _drag(c.get_global_rect().get_center(), _btn("Bo").get_global_rect().get_center())
		got = _names(Gm)
		print(scr, ": ", got)
		if got != "Cy,Bo,Ann":
			ok = false
		root.get_texture().get_image().save_png("/tmp/partyorder_%s.png" % scr)
	print("OK partyorder" if ok else "FAIL partyorder")
	quit()

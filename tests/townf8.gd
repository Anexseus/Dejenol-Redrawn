extends SceneTree
## F8 i byen med en bygning åben: udseendet skifter, byen tegnes om, og bygningen åbnes igen.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = true
	root.push_input(e)
	await _wait(2)
	var u := InputEventKey.new()
	u.keycode = k
	u.pressed = false
	root.push_input(u)
	await _wait(25)
func _run() -> void:
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Dp.set_modern(true)
	Gm.goto("town", {})
	await _wait(20)
	print("town ", main.current.get_script().resource_path.get_file(), " modern ", Dp.modern)
	for b in ["shop", "guild", "temple", "bank", "seer", "confine", "tavern", "inn"]:
		Gm.goto(b, {})
		await _wait(10)
		var t = main.current
		var m0: bool = Dp.modern
		var p0 = t._popup
		await _key(KEY_F8)
		var t2 = main.current
		var ok: bool = Dp.modern != m0 and t2 != t and t2.has_popup() and String(t2._popup.get_meta("popup")) == b
		print(b, ": modern ", m0, "->", Dp.modern, " redrawn ", t2 != t, " reopened ", t2.has_popup() and String(t2._popup.get_meta("popup")) == b, " OK " if ok else " FAIL")
		if b == "shop":
			root.get_viewport().get_texture().get_image().save_png("/tmp/shop_f8.png")
		t2.close_popup()
		await _wait(5)
	# Uden bygning: kun byen tegnes om.
	var t3 = main.current
	await _key(KEY_F8)
	print("no building: redrawn ", main.current != t3, " popup ", main.current.has_popup())
	# Bygning lukkes stadig med Forlad (goto town uden redraw).
	Gm.goto("bank", {})
	await _wait(10)
	var t4 = main.current
	Gm.goto("town", {})
	await _wait(10)
	print("leave building: same town ", main.current == t4, " popup ", main.current.has_popup())
	quit()

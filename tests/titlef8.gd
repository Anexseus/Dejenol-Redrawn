extends SceneTree
## F8 in the main menu: switches Modern UI and rebuilds the menu; Options is reopened; Create is left alone.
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
	await _wait(20)
func _run() -> void:
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Dp.set_modern(true)
	Gm.goto("title", {})
	await _wait(20)
	var t = main.current
	if t.overlay.visible:
		t._close()
	print("title ", main.current.get_script().resource_path.get_file(), " modern ", Dp.modern)
	await _key(KEY_F8)
	print("F8 menu: modern ", Dp.modern, " new node ", main.current != t, " options ", main.current.overlay.visible)
	root.get_viewport().get_texture().get_image().save_png("/tmp/title_classic.png")
	await _key(KEY_F8)
	print("F8 again: modern ", Dp.modern)
	t = main.current
	t._show_options()
	await _wait(5)
	await _key(KEY_F8)
	print("F8 in options: modern ", Dp.modern, " new node ", main.current != t, " options open ", main.current.overlay.visible, " dlg ", main.current.dlg_name)
	root.get_viewport().get_texture().get_image().save_png("/tmp/title_options_classic.png")
	t = main.current
	t._show_create()
	await _wait(5)
	t.name_edit.text = "Xyz"
	var m0: bool = Dp.modern
	await _key(KEY_F8)
	print("F8 in create: unchanged ", Dp.modern == m0, " same node ", main.current == t, " name kept ", t.name_edit.text == "Xyz")
	quit()

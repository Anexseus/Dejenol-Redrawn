extends SceneTree
## Options on the title screen must fit on the screen (1422×800, the game's base size), and Esc closes.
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
	root.size = Vector2i(1422, 800)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(10)
	var t = main.get_child(main.get_child_count() - 1)
	t._show_options()
	await _wait(5)
	var r: Rect2 = Rect2()
	for c in t.dbox.find_children("*", "Control", true, false):
		if (c as Control).is_visible_in_tree():
			r = r.merge((c as Control).get_global_rect()) if r.size != Vector2.ZERO else (c as Control).get_global_rect()
	var vis := root.get_visible_rect()
	print("dialog ", r, " skærm ", vis)
	_ok(r.end.y <= vis.end.y + 1 and r.position.y >= -1, "Options passer i højden")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/optsfit.png")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	root.push_input(ev)
	await _wait(3)
	_ok(not t.overlay.visible, "Esc lukker Options")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

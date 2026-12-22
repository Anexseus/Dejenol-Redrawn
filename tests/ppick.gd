extends SceneTree
## Portrait overview: in Create Character and on the character sheet.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _find(n: Node) -> Node:
	for c in n.get_children():
		if c.get_script() != null and String(c.get_script().resource_path).ends_with("portrait_picker.gd"):
			return c
		var r := _find(c)
		if r != null:
			return r
	return null
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var scr = main.get_child(main.get_child_count() - 1)
	scr._show_create()
	await _wait(5)
	print("før: ", scr.portrait_idx)
	scr._portrait_grid()
	await _wait(5)
	var pk = _find(root)
	print("oversigt åben: ", pk != null, " knapper: ", pk._buttons.size() if pk else 0)
	root.get_texture().get_image().save_png("/tmp/pp_create.png")
	(pk._buttons[16] as Button).emit_signal("pressed")
	await _wait(5)
	print("efter klik på 17: ", scr.portrait_idx, " lukket: ", _find(root) == null)
	root.get_texture().get_image().save_png("/tmp/pp_after.png")
	# Esc closes without changes
	scr._portrait_grid()
	await _wait(3)
	var ev := InputEventKey.new(); ev.keycode = KEY_ESCAPE; ev.pressed = true
	root.push_input(ev)
	await _wait(3)
	print("esc lukket: ", _find(root) == null, " stadig: ", scr.portrait_idx)
	print("FÆRDIG")
	quit()

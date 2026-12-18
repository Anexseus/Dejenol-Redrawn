extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(8)
	main.current.call("_show_options")
	await _wait(5)
	root.get_texture().get_image().save_png("/tmp/opts.png")
	print("FÆRDIG")
	quit()

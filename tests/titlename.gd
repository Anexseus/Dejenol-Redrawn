extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	main.current.call("_close")
	for i in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/titlename.png")
	print("title ", root.get_window().title, " user ", OS.get_user_data_dir())
	quit()

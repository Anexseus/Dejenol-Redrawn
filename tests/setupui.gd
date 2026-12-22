extends SceneTree
## Options: "From Installer…" unpacks Mordor data and Mordor II pictures from the installers.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var Gm = root.get_node("Game")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Gm.goto("title", {"options": true})
	await _wait(20)
	var t = main.current
	root.get_viewport().get_texture().get_image().save_png("/tmp/setupui_opts.png")
	t._from_setup("data", "/mnt/user-data/uploads/Downloads/MordorSetup2026.exe")
	await _wait(3)
	print("status while: ", t.mordor_status.text)
	var ms := Time.get_ticks_msec()
	while t.setup_thread != null and Time.get_ticks_msec() - ms < 120000:
		await _wait(10)
	await _wait(5)
	print("after data: ", t.mordor_status.text if is_instance_valid(t.mordor_status) else "(redrawn)", " path ", t.path_edit.text if is_instance_valid(t.path_edit) else "")
	# The picture import runs in its own thread and redraws the title afterwards.
	ms = Time.get_ticks_msec()
	while main.current == t and Time.get_ticks_msec() - ms < 120000:
		await _wait(10)
	await _wait(10)
	print("DB loaded ", root.get_node("DB").mordor_loaded, " source ", root.get_node("DB").mordor_source)
	t = main.current
	t._show_options()
	await _wait(5)
	t._from_setup("m2", "/mnt/user-data/uploads/Downloads/MordorIISetup.exe")
	ms = Time.get_ticks_msec()
	while t.setup_thread != null and Time.get_ticks_msec() - ms < 180000:
		await _wait(10)
	await _wait(5)
	print("after m2: ", t.m2_status.text)
	t._from_setup("data", "/mnt/user-data/uploads/Downloads/M1B039-M1.zip")
	print("bad file: ", t.mordor_status.text)
	quit()

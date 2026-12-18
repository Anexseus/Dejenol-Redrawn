extends SceneTree
## Vinduespositioner gemmes hver for sig for klassisk og Modern UI.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _win(main) -> Control:
	for n in main.get_tree().get_nodes_in_group("wl_windows"):
		var w := n as Control
		if w.get_meta("wl_key")[1] == "log" or String(w.get_meta("wl_key")[1]).contains("mess"):
			return w
	return main.get_tree().get_nodes_in_group("wl_windows")[0]
func _eq(a: Array, b: Array) -> bool:
	for i in 4:
		if absf(float(a[i]) - float(b[i])) > 0.001:
			return false
	return true
func _run() -> void:
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var WL = load("res://scripts/win_layout.gd")
	if FileAccess.file_exists("user://layout.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://layout.json"))
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Dp.set_modern(false)
	Gm.goto("town", {})
	await _wait(15)
	var w := _win(main)
	var key = w.get_meta("wl_key")
	print("window ", key)
	WL._apply(w, [0.1, 0.1, 0.4, 0.4])
	WL._store(w)
	# Modern: standard, flyt et andet sted hen.
	Dp.set_modern(true)
	Gm.goto("town", {})
	await _wait(15)
	w = _win(main)
	var m0 = WL._anchors(w)
	print("modern not classic pos ", not _eq(m0, [0.1, 0.1, 0.4, 0.4]))
	WL._apply(w, [0.5, 0.5, 0.9, 0.9])
	WL._store(w)
	Dp.set_modern(false)
	Gm.goto("town", {})
	await _wait(15)
	print("classic kept ", _eq(WL._anchors(_win(main)), [0.1, 0.1, 0.4, 0.4]))
	Dp.set_modern(true)
	Gm.goto("town", {})
	await _wait(15)
	print("modern kept ", _eq(WL._anchors(_win(main)), [0.5, 0.5, 0.9, 0.9]))
	WL.reset_all(main.get_tree())
	Dp.set_modern(false)
	Gm.goto("town", {})
	await _wait(15)
	print("reset modern only: classic kept ", _eq(WL._anchors(_win(main)), [0.1, 0.1, 0.4, 0.4]))
	quit()

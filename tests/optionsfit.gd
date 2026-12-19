extends SceneTree
## Begge Options-vinduer (hovedmenuen og inde i spillet) skal passe på skærmen i spillets
## grundstørrelse (1422×800), så OK-knappen altid kan nås. Også med den nye fælde-indstilling.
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
func _find_ok(n: Node) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text.replace("_", "").strip_edges() == "OK":
			return b
	return null
func _check_named(n: Node, text: String) -> bool:
	for b in n.find_children("*", "CheckBox", true, false):
		if (b as CheckBox).text == text:
			return true
	return false
func _run() -> void:
	root.size = Vector2i(1422, 800)
	var vis := root.get_visible_rect()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(10)
	var t = main.get_child(main.get_child_count() - 1)
	t._show_options()
	await _wait(5)
	var ok := _find_ok(t.dbox.get_parent().get_parent())
	_ok(ok != null and vis.encloses(ok.get_global_rect()), "hovedmenuen: OK er på skærmen")
	_ok(_check_named(t.dbox, "Fix: Chest Trap Resistance"), "hovedmenuen: fælde-indstillingen findes")
	t._close()
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host)
	var d = load("res://scripts/options_dialog.gd").open(host)
	await _wait(5)
	ok = _find_ok(d)
	_ok(ok != null and vis.encloses(ok.get_global_rect()), "i spillet: OK er på skærmen")
	_ok(_check_named(d, "Fix: Chest Trap Resistance"), "i spillet: fælde-indstillingen findes")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

extends SceneTree
## Language change with a controller (Options > Other > Language, ◀▶) in the main menu and in town: the screen
## is rebuilt without errors, and the game keeps running. Does not need the original data.
## (ci_tests.sh catches SCRIPT ERROR in the log; before the fix an error came from PadBuilding._input.)
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _key(btn: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventJoypadButton.new()
	r.button_index = btn
	r.pressed = false
	Input.parse_input_event(r)
func _to_other_tab(opts) -> void:
	for i in 8:
		if String(opts.pad.tab) == "other":
			return
		_key(JOY_BUTTON_RIGHT_SHOULDER)
		await _wait(3)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Ln = load("res://scripts/lang.gd")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var was: String = Ln.lang()
	Dp.pad_layout = "auto"
	PadS.layout_pad = true
	DBn.mordor_loaded = true
	var ok := true
	# The main menu.
	Gm.goto("title", {})
	await _wait(20)
	var t = main.current
	if t.pad_opts == null:
		t._show_pad_options()
	await _wait(5)
	await _to_other_tab(t.pad_opts)
	var before: String = Ln.lang()
	_key(JOY_BUTTON_DPAD_RIGHT)
	await _wait(30)
	if Ln.lang() == before:
		print("FEJL: sproget skiftede ikke i hovedmenuen")
		ok = false
	if main.current == t or not is_instance_valid(main.current):
		print("FEJL: hovedmenuen blev ikke bygget om")
		ok = false
	# The town (Game Options with a controller).
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var c: Dictionary = Gm.create_character("Aldric", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [c]
	Gm.roster = {"Aldric": c}
	Gm.goto("town", {})
	await _wait(30)
	var town = main.current
	town.open_options()
	await _wait(10)
	var od = null
	for ch in town.get_children():
		if ch.get_script() != null and String(ch.get_script().resource_path).ends_with("options_dialog.gd"):
			od = ch
	var po = null
	if od != null:
		for ch in od.get_children():
			if ch.get("pad") != null:
				po = ch
	if po == null:
		print("FEJL: Game Options med controller åbnede ikke i byen")
		ok = false
	else:
		await _to_other_tab(po)
		before = Ln.lang()
		_key(JOY_BUTTON_DPAD_RIGHT)
		await _wait(30)
		if Ln.lang() == before:
			print("FEJL: sproget skiftede ikke i byen")
			ok = false
		if main.current == town:
			print("FEJL: byen blev ikke bygget om")
			ok = false
	# The game keeps running: the controller works on the new screen.
	_key(JOY_BUTTON_DPAD_DOWN)
	await _wait(10)
	Ln.set_language(was)
	print("OK padlang" if ok else "FAIL padlang")
	quit(0 if ok else 1)

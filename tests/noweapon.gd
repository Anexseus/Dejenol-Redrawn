extends SceneTree
## Entering the dungeon when nobody has a weapon equipped: the town asks first. Yes goes down, No
## stays in town. With the keyboard, the mouse and a controller. Needs no original data.
var main
var Gm
var fails := 0

func _initialize() -> void:
	call_deferred("_run")

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func ok(c: bool, what: String) -> void:
	print("OK   " if c else "FAIL ", what)
	if not c:
		fails += 1

func _send(e: InputEvent) -> void:
	for down in [true, false]:
		var x := e.duplicate()
		x.pressed = down
		Input.parse_input_event(x)

func _screen() -> String:
	return String(main.current.get_script().resource_path.get_file().get_basename())

func _dialog() -> ConfirmationDialog:
	for w in main.current.find_children("*", "ConfirmationDialog", true, false):
		if w.visible and not w.is_queued_for_deletion():
			return w
	return null

func _answer(how: String, yes: bool) -> void:
	var d := _dialog()
	if how == "keyboard":
		var k := InputEventKey.new()
		k.keycode = KEY_ENTER if yes else KEY_ESCAPE
		k.physical_keycode = k.keycode
		_send(k)
	elif how == "controller":
		var j := InputEventJoypadButton.new()
		j.button_index = JOY_BUTTON_A if yes else JOY_BUTTON_B
		_send(j)
	else:
		var b: Button = d.get_ok_button() if yes else d.get_cancel_button()
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		# Events come in window pixels; the game may be scaled to the window.
		m.position = root.get_final_transform() * (Vector2(d.position) + b.get_global_rect().get_center())
		m.global_position = m.position
		var mo := InputEventMouseMotion.new()
		mo.position = m.position
		mo.global_position = m.position
		Input.parse_input_event(mo)
		_send(m)

func _run() -> void:
	var DBn = root.get_node("DB")
	Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var La = load("res://scripts/lang.gd")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var party := []
	for nm in ["Aldric", "Freya"]:
		party.append(Gm.create_character(nm, DBn.RACES.keys()[0], Gm.start_guild(), stats, "good"))
	Gm.party = party
	Gm.roster = {"Aldric": party[0], "Freya": party[1]}
	Gm.active = 0
	var was: bool = DBn.mordor_loaded
	var sword := String(DBn.ITEMS.keys()[0])
	Dp.modern = true
	for how in ["keyboard", "mouse", "controller"]:
		Dp.pad_layout = "always" if how == "controller" else "auto"
		PadS.layout_pad = how == "controller"
		PadS.active = how == "controller"
		# [weapons, answer, where it ends]
		for t in [[["", ""], false, "town"], [["", ""], true, "dungeon"], [["", sword], true, "dungeon"]]:
			DBn.mordor_loaded = false
			Gm.goto("town", {})
			await _wait(30)
			party[0]["weapon"] = t[0][0]
			party[1]["weapon"] = t[0][1]
			DBn.mordor_loaded = true
			main.current._enter_dungeon()
			main.current.call("_enter_dungeon") if _screen() == "town" else null
			DBn.mordor_loaded = false
			await _wait(5)
			var asks: bool = t[0][1] == ""
			ok((_dialog() != null) == asks, "%s, weapons %s: %s" % [how, t[0], "asks" if asks else "does not ask"])
			if asks and _dialog() != null:
				_answer(how, t[1])
			await _wait(30)
			ok(_screen() == t[2] and _dialog() == null, "%s, %s: ends in the %s" % [how, ("yes" if t[1] else "no") if asks else "armed", t[2]])
	DBn.mordor_loaded = was
	print("FAILED %d" % fails if fails else "OK   all")
	quit(1 if fails else 0)
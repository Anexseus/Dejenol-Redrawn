extends SceneTree
## Turning in a fight must not change what the party does: the keys (WASD and arrows) in the
## immersive and the windowed view, and the D-pad in the controller view. Needs no original data.
var d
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

func _key(code: int) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)

func _button(b: int) -> void:
	for down in [true, false]:
		var j := InputEventJoypadButton.new()
		j.button_index = b
		j.pressed = down
		Input.parse_input_event(j)

func _press(view: String, t: Array) -> void:
	d._pad_wait = 0.0
	if view == "controller":
		_button(t[1])
	else:
		_key(t[1])
	var n := 0
	while n < 400 and (n < 5 or d.moving):
		await process_frame
		n += 1

func _run() -> void:
	var DBn = root.get_node("DB")
	Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var c: Dictionary = Gm.create_character("Aldric", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	c["hp"] = 9999
	c["max_hp"] = 9999
	Gm.party = [c]
	Gm.roster = {"Aldric": c}
	Gm.depth = 1
	Gm.active = 0
	Dp.modern = true
	for view in ["immersive", "windowed", "controller"]:
		Dp.immersive = view == "immersive"
		Dp.pad_layout = "always" if view == "controller" else "auto"
		PadS.layout_pad = view == "controller"
		Gm.goto("dungeon", {})
		await _wait(40)
		d = main.current
		ok(d.immersive == (view == "immersive") and d.pad_mode == (view == "controller"), "%s: the right view" % view)
		var m: Dictionary = Gm.make_monster(DBn.MONSTERS.values()[0][0])
		m["alive"] = true; m["grp"] = 0; m["hp"] = 99999; m["engaged"] = false
		d._start_combat([m], false)
		await _wait(5)
		if d.combat.timer:
			d.combat.timer.stop()
		var turns := [["D-pad left", JOY_BUTTON_DPAD_LEFT, -1], ["D-pad right", JOY_BUTTON_DPAD_RIGHT, 1]] if view == "controller" \
			else [["left arrow", KEY_LEFT, -1], ["right arrow", KEY_RIGHT, 1], ["A", KEY_A, -1], ["D", KEY_D, 1]]
		# Turn while the monsters are still peaceful. When they attack, the party must fight back.
		for t in turns:
			d.combat.modes = {}
			d.combat.hostile = false
			d.combat._update_fighting()
			await _press(view, t)
			d.combat.hostile = true
			d.combat._apply_defaults()
			ok(d.in_combat and d.combat.mode_of(0) == "fight", "%s, %s before the attack: fights back (%s)" % [view, t[0], d.combat.mode_of(0)])
		for t in turns:
			d.combat.set_mode(0, "fight")
			var was: int = Gm.facing
			await _press(view, t)
			ok(Gm.facing == (was + int(t[2]) + 4) % 4, "%s, %s: turns" % [view, t[0]])
			ok(d.in_combat and d.combat.mode_of(0) == "fight" and d.combat.fighting, "%s, %s: still attacks (%s)" % [view, t[0], d.combat.mode_of(0)])
		if view == "controller":
			_button(JOY_BUTTON_Y)
		else:
			_key(KEY_G)
		await _wait(5)
		ok(d.combat.mode_of(0) == "defend", "%s: the Defend key still defends" % view)
		# Without a weapon Fight does nothing, so the warning says so instead of "Press F to fight".
		var had: bool = DBn.mordor_loaded
		var wpn: String = c["weapon"]
		DBn.mordor_loaded = true
		d.combat.hostile = true
		for w in [DBn.ITEMS.keys()[0], ""]:
			c["weapon"] = w
			for mode in ["fight", "none"]:
				d.combat.set_mode(0, mode)
				d._update_idle_warn(0.1)
				var want: String = d.NO_WEAPON if w == "" else ("" if mode == "fight" else "You are not attacking!\nPress %s to fight." % ("A" if view == "controller" else "F"))
				ok((d.idle_warn.text if d.idle_warn.visible else "") == want, "%s, weapon '%s', %s: right warning" % [view, w, mode])
		c["weapon"] = wpn
		DBn.mordor_loaded = had
		d.combat._end("fled")
		d.in_combat = false
		await _wait(5)
	print("FAILED %d" % fails if fails else "OK   all")
	quit(1 if fails else 0)
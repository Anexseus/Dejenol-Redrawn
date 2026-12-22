extends SceneTree
## Combat choice under X (controller): the tab shows each character's Combat Setting, ◀▶ changes it, a
## spell is cast every round, and a change in the middle of a fight applies right away.
## Screenshot in /tmp/kampvalg.png. Does not need the original data (the demo guild mage has spells).
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _press(btn: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventJoypadButton.new()
	r.button_index = btn
	r.pressed = false
	Input.parse_input_event(r)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var CM = load("res://scripts/cast_menu.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var party := []
	for e in [["Aldric", "warrior"], ["Merlin", "mage"]]:
		var c: Dictionary = Gm.create_character(e[0], DBn.RACES.keys()[0], e[1], stats, "good")
		c["level"] = 10
		c["mp"] = 999
		c["max_hp"] = 99999
		c["hp"] = 99999
		party.append(c)
	Gm.party = party
	Gm.roster = {}
	for c in party:
		Gm.roster[c["name"]] = c
	Gm.depth = 1
	Dp.pad_layout = "always"
	PadS.layout_pad = true
	Gm.goto("dungeon", {})
	await _wait(40)
	var d = main.current
	var ok := true
	var opts: Array = CM.combat_settings(party[1])
	if opts.size() < 4 or not String(opts[3]).begins_with("spell:"):
		print("FEJL: magikeren har ingen besværgelse som Combat Setting: ", opts)
		ok = false
	if CM.combat_settings(party[0]).size() != 3:
		print("FEJL: krigeren skal kun have Nothing/Fight/Defend")
		ok = false
	# X opens Cast/Use; the last tab is the combat choice.
	d._spell_button()
	await _wait(6)
	var cm = d._overlay()
	if cm == null or cm.pad == null:
		print("FEJL: X åbnede ikke Cast/Use i controller-stil")
		quit(1)
		return
	var tabs: Array = cm.pad_tabs()
	if String(tabs[tabs.size() - 1][0]) != "combat":
		print("FEJL: ingen Kampvalg-fane: ", tabs)
		ok = false
	_press(JOY_BUTTON_LEFT_SHOULDER)   # from the first tab around to the last
	await _wait(4)
	if cm.pad.tab != "combat" or cm.pad.rows.size() != 2:
		print("FEJL: Kampvalg viser ikke gruppen (fane %s, %d rækker)" % [cm.pad.tab, cm.pad.rows.size()])
		ok = false
	# Merlin: D-pad down, then right twice: Fight -> Defend -> first spell.
	_press(JOY_BUTTON_DPAD_DOWN)
	await _wait(2)
	for i in 2:
		_press(JOY_BUTTON_DPAD_RIGHT)
		await _wait(2)
	var want := String(opts[3])
	if String(party[1].get("default_mode", "")) != want:
		print("FEJL: ◀▶ gav ", party[1].get("default_mode", ""), ", ventede ", want)
		ok = false
	if not String(cm.pad.detail.text).contains("▶"):
		print("FEJL: detaljerne viser ikke det valgte")
		ok = false
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/kampvalg.png")
	# Left from Fight wraps around to the last spell; right back again.
	_press(JOY_BUTTON_DPAD_UP)
	await _wait(2)
	_press(JOY_BUTTON_DPAD_LEFT)
	await _wait(2)
	if String(party[0].get("default_mode", "")) != "none":
		print("FEJL: venstre fra Fight gav ", party[0].get("default_mode", ""))
		ok = false
	_press(JOY_BUTTON_DPAD_RIGHT)
	await _wait(2)
	_press(JOY_BUTTON_B)
	await _wait(4)
	# Combat: Merlin casts his spell by himself; if switched to Defend, it applies at once.
	var gs: Array = [[Gm.def_id(DBn.MONSTERS[1][0]), 3]]
	var mons: Array = Gm.monsters_from_groups(gs)
	mons[0]["engaged"] = true
	for m in mons:
		m["hp"] = 99999
	d._start_combat(mons, false)
	await _wait(4)
	var ord: Dictionary = d.combat.orders.get(1, {})
	if String(ord.get("kind", "")) != "spell" or "spell:" + String(ord.get("spell", "")) != want:
		print("FEJL: Combat Setting-besværgelsen blev ikke lagt som ordre: ", ord)
		ok = false
	if d.combat.mode_of(0) != "fight":
		print("FEJL: krigeren går ikke til angreb af sig selv")
		ok = false
	d._spell_button()
	await _wait(6)
	cm = d._overlay()
	cm.pad._set_tab("combat")
	await _wait(2)
	cm.change_setting(1, 1)    # spell -> next (next spell or around to Nothing)
	cm.change_setting(-1, 1)   # and back
	party[1]["default_mode"] = "defend"
	d.default_mode_changed(1)
	await _wait(2)
	if d.combat.orders.has(1) or d.combat.mode_of(1) != "defend":
		print("FEJL: skift midt i kampen gjaldt ikke straks: ", d.combat.orders.get(1, {}), " ", d.combat.mode_of(1))
		ok = false
	print("OK" if ok else "FAIL")
	quit(0 if ok else 1)

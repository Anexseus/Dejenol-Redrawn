extends SceneTree
## The immersive dungeon with mouse and keyboard (Display.immersive): full 3D picture and the party as cards
## at the bottom, C/B open the character sheet and bag, Esc closes, V switches to the windows and back.
## Screenshots in /tmp/immersive_*.png. Does not need the original data.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _key(code: int, shift := false) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.shift_pressed = shift
	k.pressed = true
	Input.parse_input_event(k)
	var u := k.duplicate()
	u.pressed = false
	Input.parse_input_event(u)
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/immersive_%s.png" % n)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var was_modern: bool = Dp.modern
	var was_imm: bool = Dp.immersive
	var was_layout: String = Dp.pad_layout
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var party := []
	for nm in ["Aldric", "Freya", "Gareth"]:
		party.append(Gm.create_character(nm, DBn.RACES.keys()[0], Gm.start_guild(), stats, "good"))
	Gm.party = party
	Gm.roster = {}
	for c in party:
		Gm.roster[c["name"]] = c
	for id in DBn.ITEMS.keys().slice(0, 4):
		Gm.party[0]["bag"].append(String(id))
	Gm.depth = 1
	Gm.active = 0
	Dp.set_modern(true)
	Dp.immersive = true
	Dp.pad_layout = "auto"
	PadS.layout_pad = false
	Gm.goto("dungeon", {})
	await _wait(40)
	var d = main.current
	var ok := true
	if not d.immersive or d.pad_mode or d.pad_party == null or d.pad_party.get_child_count() < 3:
		print("FEJL: immersive blev ikke bygget")
		ok = false
	if d.sheets == null or d.sheets.char_win.visible or d.sheets.obj_win.visible:
		print("FEJL: karakterark/taske skal være skjult fra start")
		ok = false
	await _shot("dungeon")
	_key(KEY_C)
	await _wait(4)
	if not d.sheets.char_win.visible:
		print("FEJL: C åbnede ikke karakterarket")
		ok = false
	_key(KEY_B)
	await _wait(4)
	if not d.sheets.obj_win.visible:
		print("FEJL: B åbnede ikke tasken")
		ok = false
	await _shot("sheets")
	_key(KEY_ESCAPE)
	await _wait(4)
	if d.sheets.char_win.visible or d.sheets.obj_win.visible:
		print("FEJL: Esc lukkede ikke vinduerne")
		ok = false
	# A click on the selected character's card opens the sheet; another card selects that character.
	d._card_click(1)
	await _wait(2)
	if Gm.active != 1 or d.sheets.char_win.visible:
		print("FEJL: klik på et andet kort skulle vælge karakteren")
		ok = false
	d._card_click(1)
	await _wait(2)
	if not d.sheets.char_win.visible:
		print("FEJL: klik på den valgte karakters kort åbnede ikke arket")
		ok = false
	d._imm_toggle_char()
	_key(KEY_N, true)
	await _wait(2)
	if Gm.active != 0:
		print("FEJL: Shift+N valgte ikke forrige karakter (%d)" % Gm.active)
		ok = false
	_key(KEY_M)
	await _wait(6)
	if d.big_map == null or not is_instance_valid(d.big_map):
		print("FEJL: M åbnede ikke det store kort")
		ok = false
	await _shot("bigmap")
	_key(KEY_ESCAPE)
	await _wait(4)
	if d.big_map != null and is_instance_valid(d.big_map):
		print("FEJL: Esc lukkede ikke det store kort")
		ok = false
	if d.pad_prompts.get_child_count() < 5:
		print("FEJL: knaplisten mangler")
		ok = false
	# V: back to the windows.
	_key(KEY_V)
	await _wait(40)
	d = main.current
	if d.immersive or d.full_view or Dp.immersive:
		print("FEJL: V skiftede ikke til vinduerne")
		ok = false
	await _shot("windowed")
	_key(KEY_V)
	await _wait(40)
	d = main.current
	if not d.immersive or not Dp.immersive:
		print("FEJL: V skiftede ikke tilbage til immersive")
		ok = false
	# Combat in immersive: the fight's buttons can be clicked, and the button list shows the combat keys.
	var gs: Array = [[Gm.def_id(DBn.MONSTERS[1][0]), 2]]
	var mons: Array = Gm.monsters_from_groups(gs)
	mons[0]["engaged"] = true
	for m in mons:
		m["hp"] = 99999
	for c in Gm.party:
		c["max_hp"] = 99999
		c["hp"] = 99999
	d._start_combat(mons, false)
	await _wait(10)
	if not d.in_combat or not (d.combat.get("buttons") as Control).is_visible_in_tree():
		print("FEJL: kampens knapper skal kunne klikkes i immersive")
		ok = false
	await _shot("combat")
	# Switch to the windows in the middle of a fight: the fight continues.
	var mref: Array = d.combat.monsters
	d._toggle_immersive()
	await _wait(40)
	d = main.current
	if d.immersive or not d.in_combat or not is_same(d.combat.monsters, mref):
		print("FEJL: kampen fulgte ikke med ved V")
		ok = false
	d._toggle_immersive()
	await _wait(40)
	d = main.current
	if not d.immersive or not d.in_combat:
		print("FEJL: kampen fulgte ikke med tilbage til immersive")
		ok = false
	# The controller takes over: the controller layout, not immersive.
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	PadS.note_input(jb)
	await _wait(90)
	d = main.current
	if not d.pad_mode or d.immersive:
		print("FEJL: controlleren skulle give controller-layoutet")
		ok = false
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(300, 0)
	PadS.note_input(mm)
	await _wait(90)
	d = main.current
	if d.pad_mode or not d.immersive:
		print("FEJL: musen skulle give immersive igen")
		ok = false
	# The controller takes over: the controller layout, not immersive.
	PadS.layout_pad = false
	Dp.set_immersive(was_imm)
	Dp.pad_layout = was_layout
	Dp.set_modern(was_modern)
	print("OK immersive" if ok else "FAIL immersive")
	quit(0 if ok else 1)

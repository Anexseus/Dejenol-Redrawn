extends SceneTree
## Main menu, Options (main menu and in the game) and the manual with a controller (UI.pad_ui).
## Screenshots in /tmp/padmenu_*.png. Does not need the original data.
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
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padmenu_%s.png" % n)
func _run() -> void:
	var Gm = root.get_node("Game")
	var Snd = root.get_node("Sound")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Dp.pad_layout = "auto"
	PadS.layout_pad = true
	# The game needs Mordor 1.1 data (otherwise Options opens by itself); the test pretends.
	root.get_node("DB").mordor_loaded = true
	Gm.goto("title", {})
	await _wait(20)
	var t = main.current
	var ok := true
	if t.pad_opts != null:
		t._close_pad_options()   # opens by itself without Mordor data
		await _wait(3)
	# The main menu keeps its layout; the selected button glows.
	var first: Button = t._entries[0]["btn"]
	if not first.has_focus():
		print("FEJL: første knap i hovedmenuen er ikke markeret")
		ok = false
	await _shot("title")
	_key(JOY_BUTTON_DPAD_DOWN)
	await _wait(2)
	await _shot("title2")
	var optb: Button = null
	for e in t._entries:
		if String(e["text"]) == "Options...":
			optb = e["btn"]
	optb.grab_focus()
	await _wait(2)
	if first.has_focus() or not optb.has_focus():
		print("FEJL: markeringen flytter sig ikke")
		ok = false
	_key(JOY_BUTTON_A)
	await _wait(5)
	if t.pad_opts == null:
		print("FEJL: Options åbnede ikke")
		ok = false
	else:
		var vol: float = Snd.music_volume
		_key(JOY_BUTTON_DPAD_LEFT)
		await _wait(2)
		if is_equal_approx(vol, Snd.music_volume) and vol > 0.0:
			print("FEJL: ◀ ændrer ikke musikken")
			ok = false
		_key(JOY_BUTTON_DPAD_RIGHT)
		await _wait(2)
		await _shot("options")
		_key(JOY_BUTTON_RIGHT_SHOULDER)
		await _wait(3)
		if t.pad_opts.pad.tab != "display":
			print("FEJL: RB skifter ikke fane i Options")
			ok = false
		_key(JOY_BUTTON_RIGHT_SHOULDER)
		_key(JOY_BUTTON_RIGHT_SHOULDER)
		await _wait(3)
		var fx = Dp.fix_mdef
		_key(JOY_BUTTON_A)
		await _wait(2)
		if Dp.fix_mdef == fx:
			print("FEJL: A skifter ikke en rettelse")
			ok = false
		await _shot("options_bugs")
		_key(JOY_BUTTON_A)
		await _wait(2)
		_key(JOY_BUTTON_B)
		await _wait(4)
		if t.pad_opts != null or not optb.has_focus():
			print("FEJL: B lukker ikke Options")
			ok = false
	# The manual.
	var MD = load("res://scripts/manual_dialog.gd")
	MD.open(t)
	await _wait(6)
	var md = null
	for ch in t.get_children():
		if ch.get_script() == MD:
			md = ch
	if md == null or md.pad == null:
		print("FEJL: manualen har ikke controller-udgaven")
		ok = false
	else:
		_key(JOY_BUTTON_DPAD_DOWN)
		await _wait(3)
		await _shot("manual")
		# The controls of the current layout only, in both languages.
		var MT = load("res://scripts/manual_text.gd")
		for src in [MT.DA, MT.EN]:
			var with_pad: String = MT.for_layout(src, true)
			var with_keys: String = MT.for_layout(src, false)
			for w in ["Shift+1", "Alt+1-4", "(F)", "1-4,", "Q/E"]:
				if with_pad.contains(w) or not with_keys.contains(w):
					print("FEJL: the manual shows the wrong controls: ", w)
					ok = false
			if (with_pad + with_keys).contains("@pad") or (with_pad + with_keys).contains("@key"):
				print("FEJL: a layout mark is left in the manual")
				ok = false
		for i in md.topics.size():
			if String(md.topics[i]["title"]) in ["Combat", "Kamp"]:
				md.pad._select(i)
		await _wait(3)
		await _shot("manual_combat")
		# The tables must not break words (Gnom/e); see the picture of the character page.
		for i in md.topics.size():
			if String(md.topics[i]["title"]) in ["Characters", "Karakterer"]:
				md.pad._select(i)
		await _wait(3)
		await _shot("manual_chars")
		for k in 4:
			md.pad.detail.get_v_scroll_bar().value += 420
			await _wait(2)
			await _shot("manual_chars%d" % k)
		_key(JOY_BUTTON_B)
		await _wait(3)
		if is_instance_valid(md) and not md.is_queued_for_deletion():
			print("FEJL: B lukker ikke manualen")
			ok = false
	# Create Character with a controller: its own screen, ◀▶ changes race, A opens the keyboard.
	t._show_create()
	await _wait(6)
	if t.pad_create == null:
		print("FEJL: Create Character har ikke controller-udgaven")
		ok = false
	else:
		var r0: int = t.race_opt.selected
		t.pad_create.pad._select(1)   # Race
		await _wait(2)
		_key(JOY_BUTTON_DPAD_RIGHT)
		await _wait(3)
		if t.race_opt.selected == r0 and t.race_opt.item_count > 1:
			print("FEJL: ◀▶ skifter ikke race")
			ok = false
		t.pad_create.pad._select(0)   # Name
		await _wait(2)
		_key(JOY_BUTTON_A)
		await _wait(4)
		if not load("res://scripts/pad_keyboard.gd").is_open(self):
			print("FEJL: A åbner ikke skærmtastaturet")
			ok = false
		await _shot("keyboard")
		_key(JOY_BUTTON_A)   # Q (upper case, first letter)
		await _wait(2)
		_key(JOY_BUTTON_DPAD_RIGHT)
		await _wait(1)
		_key(JOY_BUTTON_A)   # w
		await _wait(2)
		_key(JOY_BUTTON_START)
		await _wait(4)
		if t.name_edit.text != "Qw":
			print("FEJL: tastaturet skrev ikke navnet (%s)" % t.name_edit.text)
			ok = false
		t.pad_create.pad.step_tab(1)
		await _wait(3)
		await _shot("create")
		_key(JOY_BUTTON_B)
		await _wait(4)
		if t.pad_create != null or t.overlay.visible:
			print("FEJL: B lukker ikke Create Character")
			ok = false
	# Game Options inside the game.
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var c: Dictionary = Gm.create_character("Aldric", root.get_node("DB").RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [c]
	Gm.roster = {"Aldric": c}
	Gm.goto("town", {})
	await _wait(20)
	var od = load("res://scripts/options_dialog.gd").open(main.current)
	await _wait(5)
	await _shot("gameoptions")
	_key(JOY_BUTTON_B)
	await _wait(3)
	if is_instance_valid(od) and not od.is_queued_for_deletion():
		print("FEJL: B lukker ikke Game Options")
		ok = false
	root.get_tree().paused = false
	# Unload Character from the controller menu (changes screen in the middle of a button press).
	Gm.loaded = "Aldric"
	Gm.loaded_verified = true
	Gm.goto("title", {})
	await _wait(20)
	var t2 = main.current
	if t2.pad_opts != null:
		t2._close_pad_options()
		await _wait(3)
	for e in t2._entries:
		if String(e["text"]) == "Unload Character":
			(e["btn"] as Button).grab_focus()
	await _wait(2)
	_key(JOY_BUTTON_A)
	await _wait(10)
	if Gm.loaded != "" or main.current == t2 or not is_instance_valid(main.current):
		print("FEJL: Unload Character med A virkede ikke")
		ok = false
	# Load Character with a controller: list, A, password on the keyboard.
	var c2: Dictionary = Gm.create_character("Bryn", root.get_node("DB").RACES.keys()[0], Gm.start_guild(), stats, "good")
	c2["pw"] = Gm.pw_hash("Q")
	Gm.roster["Bryn"] = c2
	Gm.save_roster()
	var t3 = main.current
	if t3.pad_opts != null:
		t3._close_pad_options()
		await _wait(3)
	t3._show_load()
	await _wait(8)
	if t3.pad_pick == null:
		print("FEJL: Load Character fik ikke controller-skærmen")
		ok = false
	else:
		t3.pad_pick.pad._select(1)   # Bryn (alphabetically after Aldric)
		await _wait(2)
		await _shot("load")
		_key(JOY_BUTTON_A)
		await _wait(4)
		_key(JOY_BUTTON_A)   # Q
		await _wait(2)
		_key(JOY_BUTTON_START)
		await _wait(10)
		if Gm.loaded != "Bryn":
			print("FEJL: Load Character med kode virkede ikke (%s)" % Gm.loaded)
			ok = false
	# The update button: found with Check Now in Options, and with the D-pad from the main menu.
	Gm.loaded = ""
	Gm.goto("title", {})
	await _wait(20)
	var t4 = main.current
	if t4.pad_opts != null:
		t4._close_pad_options()
		await _wait(3)
	var info := {"ok": true, "newer": true, "tag": "v9.0.0", "notes": "Notes", "page": "", "url": "",
		"size": 1, "asset": "", "msg": "Version 9.0.0"}
	t4._show_pad_options()
	await _wait(3)
	t4.pad_opts.pad._set_tab("other")
	var U = load("res://scripts/updater.gd")
	U.last_info = info
	t4._on_update_checked(info)
	await _wait(3)
	var upd_row := -1
	for i in t4.pad_opts.pad.rows.size():
		if String(t4.pad_opts.pad.rows[i].get("key", "")) == "upd":
			upd_row = i
	t4.pad_opts.pad._select(upd_row)
	await _wait(2)
	_key(JOY_BUTTON_A)
	await _wait(6)
	var fo: Control = root.get_viewport().gui_get_focus_owner()
	if t4.pad_opts != null or not t4._in_update() or fo == null or not t4.dbox.is_ancestor_of(fo):
		print("FEJL: the update window did not open from Options with A")
		ok = false
	await _shot("update")
	_key(JOY_BUTTON_B)
	await _wait(5)
	if t4.overlay.visible or not t4.upd_notice.visible:
		print("FEJL: B did not close the update window")
		ok = false
	for e in t4._entries:
		if String(e["text"]) == "About...":
			(e["btn"] as Button).grab_focus()
	await _wait(2)
	_key(JOY_BUTTON_DPAD_DOWN)
	await _wait(3)
	if root.get_viewport().gui_get_focus_owner() != t4.upd_notice:
		print("FEJL: the update button cannot be reached with the D-pad")
		ok = false
	await _shot("updnotice")
	_key(JOY_BUTTON_A)
	await _wait(6)
	if not t4._in_update():
		print("FEJL: A on the update button did not open the window")
		ok = false
	_key(JOY_BUTTON_B)
	await _wait(3)
	U.last_info = {}
	# Clean up: no loaded test character for the next tests.
	Gm.loaded = ""
	Gm.loaded_verified = false
	Gm.remember_loaded("")
	Gm.roster.erase("Bryn")
	Gm.save_roster()
	root.get_node("DB").mordor_loaded = false
	if ok:
		print("OK padmenus")
	quit(0 if ok else 1)

extends SceneTree
## The controller character sheet: five tabs, everything about the character on one page that fits
## without scrolling, choosing a portrait, and details for buffers and companions.
## Screenshots in /tmp/padsheet_*.png.
var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/padsheet_%s.png" % nm)


func _press(b: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(5)


## All text on the page, one string.
func _text(n: Node) -> String:
	var out := []
	for l in n.find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree():
			out.append((l as Label).text)
	return "|".join(out)


func _run() -> void:
	var G = root.get_node("Game")
	var DBn = root.get_node("DB")
	var D = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var LangS = load("res://scripts/lang.gd")
	var Pics = load("res://scripts/mordor_pics.gd")
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var was_layout: String = D.pad_layout
	var was_lang: String = LangS.lang()
	DBn.ITEMS["t_ring"] = {"name": "Test Ring", "type": "misc", "itype": 21, "guilds": [], "use": 0,
		"price": 10, "req": {}, "mods": {"str": 2, "dex": -1}}
	var stats := {"str": 18, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	# A new character, and one with as much on the page as it will normally hold.
	var c: Dictionary = G.create_character("Aldric", DBn.RACES.keys()[0], G.start_guild(), stats, "good")
	var b: Dictionary = G.create_character("Brunhilde", DBn.RACES.keys()[1], G.start_guild(), stats, "good")
	b["ring"] = "t_ring"
	b["xp"] = 123456789
	b["total_xp"] = 987654321
	b["kills"] = 12345
	b["guild_levels"] = {}
	for g in DBn.GUILDS.keys().slice(0, 4):
		b["guild_levels"][g] = 28
	b["quest"] = {"type": "monster", "name": "Ancient Red Dragon"}
	var mon: Dictionary = G.make_companion(G.monsters_from_groups([[G.def_id(DBn.MONSTERS[1][0]), 1]])[0], 2, 0)
	mon["hp"] = 40
	mon["max_hp"] = 50
	b["companions"] = [mon]
	G.party = [c, b]
	G.roster = {"Aldric": c, "Brunhilde": b}
	D.pad_layout = "always"
	PadS.layout_pad = true
	for lang in ["en", "da"]:
		LangS.language = lang
		LangS.apply_locale()
		G.active = 0
		G.goto("town", {})
		await _wait(20)
		await _press(JOY_BUTTON_X)
		var sheet = main.current.pad_sheet_ui
		var pad = sheet.pad
		_ok(pad.tabs.size() == 5 and pad.tab == "items" and not pad.page_panel.visible, lang + ": five tabs, opens on the bag")
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		_ok(pad.tab == "char" and pad.page_panel.visible and not pad.body_box.visible, lang + ": RB shows the page")
		await _shot("%s_new" % lang)
		b["ail"] = {"poison": 1, "seeinv": 1, "levitate": 1}   # after the city has healed it
		G.active = 1
		sheet.refresh()
		await _wait(5)
		var bar: VScrollBar = pad.page_scroll.get_v_scroll_bar()
		_ok(bar.max_value <= bar.page + 1.0, "%s: a full page fits (%d of %d)" % [lang, bar.max_value, bar.page])
		var txt := _text(pad.page_panel)
		for want in ["18 (+2)", "123.456.789", "12.345", LangS.msg("Poisoned"), LangS.t("Modstand"), "Ancient Red Dragon"]:
			_ok(txt.contains(want), "%s: page has %s" % [lang, want])
		await _shot("%s_full" % lang)
		# A opens the portraits, down + A picks the next one, B leaves without a change.
		var was: int = Pics.portrait_of(b)
		await _press(JOY_BUTTON_A)
		_ok(sheet.busy() and pad.body_box.visible and pad.detail_box.visible, lang + ": A opens the portraits")
		await _shot("%s_portrait" % lang)
		await _press(JOY_BUTTON_B)
		_ok(not sheet.busy() and pad.page_panel.visible and Pics.portrait_of(b) == was, lang + ": B cancels")
		await _press(JOY_BUTTON_A)
		await _press(JOY_BUTTON_DPAD_DOWN)
		await _press(JOY_BUTTON_A)
		_ok(Pics.portrait_of(b) == Pics.step_portrait(was, 1) and pad.page_panel.visible, lang + ": A picks the portrait")
		# Buffers: the details show what lies there.
		G.set_buffer(b, 0, "item", "t_ring")
		pad._set_tab("buffers")
		await _wait(5)
		_ok(pad.detail_box.visible, lang + ": buffer 1 shows its item")
		await _shot("%s_buffers" % lang)
		await _press(JOY_BUTTON_DPAD_DOWN)
		_ok(pad.detail.visible and pad.detail.text != "", lang + ": an empty buffer explains the wheel")
		pad._set_tab("comp")
		await _wait(5)
		_ok(_text(pad.detail_box).contains("40/50"), lang + ": companion details")
		await _shot("%s_comp" % lang)
		pad._set_tab("items")
		await _wait(5)
		await _shot("%s_items" % lang)
		# The bag has two sections: what is worn and what is only carried.
		_ok(pad.rows.size() == 1 and _text(pad.list_box).contains(LangS.t("I tasken") + " (0)|" + LangS.t("(intet her)")),
			lang + ": an empty bag says so")
		var worn := {}
		for slot in DBn.SLOTS:
			worn[slot] = b.get(slot, "")
			b[slot] = "t_ring"
		b["bag"] = []
		for i in 8:
			b["bag"].append("t_ring")
		var n_worn: int = DBn.SLOTS.size()
		sheet.refresh()
		await _wait(5)
		_ok(_text(pad.list_box).contains("%s (%d)" % [LangS.t("Båret"), n_worn]) and _text(pad.list_box).contains(LangS.t("I tasken") + " (8)"),
			lang + ": both headings with their numbers")
		await _press(JOY_BUTTON_DPAD_RIGHT)
		await _wait(5)
		var head: Control = pad._heads["bag"]
		var view: Rect2 = pad.list_scroll.get_global_rect()
		_ok(pad.sel == n_worn and view.encloses(head.get_global_rect()) and view.encloses(pad.row_ctrls[pad.sel].get_global_rect()),
			lang + ": right jumps to the bag and shows its heading")
		await _shot("%s_sections" % lang)
		await _press(JOY_BUTTON_DPAD_LEFT)
		await _wait(5)
		_ok(pad.sel == 0 and view.encloses((pad._heads["worn"] as Control).get_global_rect()), lang + ": left jumps back to the top")
		await _shot("%s_sections_top" % lang)
		for slot in worn:
			b[slot] = worn[slot]
		# Drop on the third thing: the question starts on "No", so A twice keeps it.
		b["bag"] = ["t_ring", "t_ring", "t_ring", "t_ring"]
		sheet.refresh()
		pad._select(3)
		await _press(JOY_BUTTON_RIGHT_STICK)
		_ok(sheet.busy() and pad.sel == 0, lang + ": the question starts on the first answer")
		await _press(JOY_BUTTON_A)
		_ok(not sheet.busy() and b["bag"].size() == 4 and pad.sel == 3, lang + ": No keeps the item and the marked row")
		await _press(JOY_BUTTON_RIGHT_STICK)
		await _press(JOY_BUTTON_DPAD_DOWN)
		await _press(JOY_BUTTON_A)
		_ok(b["bag"].size() == 3, lang + ": Yes drops it")
		b["bag"] = []
	LangS.language = was_lang
	LangS.apply_locale()
	D.pad_layout = was_layout
	DBn.ITEMS.erase("t_ring")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

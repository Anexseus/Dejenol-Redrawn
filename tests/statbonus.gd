extends SceneTree
## Natural stats and the equipment's bonus are shown apart, "18 (+2)", on the character sheet with
## mouse and keyboard and with a controller, in both languages. Screenshots in /tmp/statbonus_*.png.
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
	root.get_texture().get_image().save_png("/tmp/statbonus_%s.png" % nm)


## The sheet's rows for stats: {"str": "18 (+2)", ...}
func _shown(n: Node, out: Dictionary) -> Dictionary:
	if n.has_meta("stat") and (n as Control).is_visible_in_tree():
		for l in n.get_children():
			if l is Label and (l as Label).text != "" and (l as Label).text[0].is_valid_int():
				out[n.get_meta("stat")] = (l as Label).text
	for ch in n.get_children():
		_shown(ch, out)
	return out


func _run() -> void:
	var G = root.get_node("Game")
	var DBn = root.get_node("DB")
	var D = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var LangS = load("res://scripts/lang.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var was_layout: String = D.pad_layout
	var was_lang: String = LangS.lang()
	DBn.ITEMS["t_ring"] = {"name": "Test Ring", "type": "misc", "itype": 21, "guilds": [], "use": 0,
		"price": 10, "req": {}, "mods": {"str": 2, "dex": -1}}
	var c: Dictionary = G.create_character("Aldric", DBn.RACES.keys()[0], G.start_guild(),
		{"str": 18, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}, "good")
	c["ring"] = "t_ring"
	G.party = [c]
	G.roster = {"Aldric": c}
	G.active = 0
	_ok(G.stat_text(c, "str") == "18 (+2)", "bonus: " + G.stat_text(c, "str"))
	_ok(G.stat_text(c, "dex") == "17 (-1)", "penalty: " + G.stat_text(c, "dex"))
	_ok(G.stat_text(c, "int") == "16", "no equipment: " + G.stat_text(c, "int"))
	for lang in ["en", "da"]:
		LangS.language = lang
		LangS.apply_locale()
		# Mouse and keyboard
		D.pad_layout = "never"
		PadS.layout_pad = false
		G.goto("town", {})
		await _wait(20)
		for tab in ["stats", "char"]:
			main.current.sheets._set_tab(tab)
			await _wait(5)
			var got := _shown(main.current, {})
			_ok(got.get("str") == "18 (+2)" and got.get("dex") == "17 (-1)" and got.get("int") == "16",
				"mouse %s %s: %s" % [lang, tab, got])
			await _shot("mouse_%s_%s" % [lang, tab])
		# Controller
		D.pad_layout = "always"
		PadS.layout_pad = true
		G.goto("town", {})
		await _wait(20)
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_X
		e.pressed = true
		Input.parse_input_event(e)
		await _wait(6)
		var sheet = main.current.pad_sheet_ui
		_ok(sheet != null, "controller %s: the sheet is open" % lang)
		if sheet == null:
			continue
		for tab in ["stats", "char"]:
			var rows: Array = sheet._info_rows(tab, c)
			var sub := {}
			for r in rows:
				if r.has("stat"):
					sub[r["stat"]] = r["sub"]
					if r["stat"] == "str":
						var want := "Fra udstyr: +2\nI alt: 20" if lang == "da" else "From equipment: +2\nTotal: 20"
						_ok(String(sheet.pad_detail(tab, r)).ends_with(want), "controller %s %s: detail" % [lang, tab])
			_ok(sub.get("str") == "18 (+2)" and sub.get("dex") == "17 (-1)" and sub.get("int") == "16",
				"controller %s %s: %s" % [lang, tab, sub])
		sheet.pad._set_tab("stats")
		await _wait(3)
		for i in sheet.pad.rows.size():
			if sheet.pad.rows[i].get("stat", "") == "str":
				sheet.pad._select(i)
		await _wait(6)
		await _shot("pad_%s" % lang)
	LangS.language = was_lang
	LangS.apply_locale()
	D.pad_layout = was_layout
	DBn.ITEMS.erase("t_ring")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

extends Control
## The morgue with the original's layout: Raise Character, Hire Rescuers, Grab Body, Exit.

var box: VBoxContainer
var msg_label: Label
var mode := ""
var x_spin: SpinBox
var who_opt: OptionButton
var who_names: Array = []
var y_spin: SpinBox
var lv_spin: SpinBox
var cost_lbl: Label


func _ready() -> void:
	add_child(UI.desktop())
	var pair := UI.centered_window("Morgue")
	add_child(pair[0])
	var root := UI.vbox(8)
	root.custom_minimum_size.x = 560
	UI.window_body(pair[1]).add_child(root)
	var head := UI.label("Welcome to the Morgue!", 30, Color(0.0, 0.2, 1.0))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	root.add_child(grid)
	for b in [["Raise Character", "raise"], ["Hire Rescuers", "rescue"], ["Grab Body", "grab"]]:
		var btn := UI.button(b[0], _set_mode.bind(b[1]))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(btn)
	box = UI.vbox(6)
	root.add_child(box)
	msg_label = UI.wrap_label("", 14, UI.GOOD)
	root.add_child(msg_label)
	var bottom := UI.hbox(6)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(bottom)
	bottom.add_child(UI.access(UI.button("Exit", _exit, 160), "x"))
	_refresh()


func _exit() -> void:
	# A dead character who visited the morgue alone is sent back to the main menu.
	if Game.party_dead():
		Game.end_session()
		Game.goto("title", {})
	else:
		Game.goto("town", {})


func say(text: String) -> void:
	msg_label.text = text.replace("[color=#b00000]", "").replace("[color=#b05000]", "").replace("[/color]", "")


func _set_mode(m: String) -> void:
	mode = m
	msg_label.text = ""
	_refresh()


## The one who pays: the active character (if you are dead yourself, you pay with your own gold).
func _payer() -> Dictionary:
	return Game.active_char()


func _dead_here() -> Array:
	var out := []
	for c in Game.party:
		if not c["alive"]:
			out.append(c)
	for nm in Game.roster:
		var c: Dictionary = Game.roster[nm]
		if not c["alive"] and not Game.in_party(nm) and int(c["loc"][0]) == 0:
			out.append(c)
	return out


func _refresh() -> void:
	UI.clear(box)
	var payer := _payer()
	match mode:
		"raise":
			box.add_child(UI.label(Lang.t("%s betaler (%s guld på sig, %s i banken).") % [payer.get("name", "?"),
				Game.fmt(int(payer.get("gold", 0))), Game.fmt(int(payer.get("bank_gold", 0)))], 13, UI.DIM))
			for pc in Game.alive_members():
				var cc := Game.carried_companion(pc)
				if cc.is_empty():
					continue
				var cl := UI.hbox(8)
				box.add_child(cl)
				var ccost := Game.companion_raise_cost(cc)
				cl.add_child(UI.expand(UI.label("%s (carried by %s) – chance of success is %d%%" % [
					Game.comp_name(cc), pc["name"], mini(98, 75 + int(cc.get("con", 10)))], 14)))
				var cb := UI.button("Raise %s for %s" % [Game.comp_name(cc), Game.fmt(ccost)], func():
					say(Game.raise_companion(pc, _payer()))
					Game.save_game()
					_refresh())
				cb.disabled = Game.purse_of(payer) < ccost
				cl.add_child(cb)
			var dead := _dead_here()
			if dead.is_empty():
				box.add_child(UI.label("No characters to resurrect!", 15))
			for c in dead:
				var line := UI.hbox(8)
				box.add_child(line)
				# Your own body: +40 and right away. Someone else: +10, and the dead one must say yes themselves.
				var own := String(c["name"]) == String(payer.get("name", ""))
				var cost := Game.morgue_fee(c) if own else Game.raise_cost(c)
				var why := Game.raise_refusal(c, "morgue")
				var info := "%s – chance of success is %d%%" % [c["name"], Game.raise_chance(c, 0 if own else -1)]
				if why != "":
					info = "%s – %s" % [c["name"], why]
				elif not own and not Game.pending_raise(c).is_empty():
					info = "%s – Raise already cast on Character!" % c["name"]
				var l := UI.label(info, 14)
				l.clip_text = true
				line.add_child(UI.expand(l))
				var txt := "Raise (guild pays)" if cost == 0 else "Raise (%s gold)" % Game.fmt(cost)
				var b := UI.button(txt, _raise.bind(c))
				b.disabled = Game.purse_of(payer) < cost or why != "" or (not own and not Game.pending_raise(c).is_empty())
				line.add_child(b)
		"rescue":
			box.add_child(UI.wrap_label(Lang.t("Vi skal have rigtige koordinater (X,Y,niveau), før vi kan sende redningsfolk af sted! De står øverst i vinduet i dybet."), 13))
			# FIND CHARACTER: everyone except the one asking (FRMMORG.BAS:110-113).
			var row0 := UI.hbox(6)
			box.add_child(row0)
			row0.add_child(UI.label("Character's Name?", 14))
			who_opt = OptionButton.new()
			who_names = []
			for nm in Game.roster:
				if String(nm) != String(_payer().get("name", "")):
					who_names.append(String(nm))
					who_opt.add_item(String(nm))
			row0.add_child(who_opt)
			var row := UI.hbox(6)
			box.add_child(row)
			x_spin = _spin(row, "X", 1, 30)
			y_spin = _spin(row, "Y", 1, 30)
			lv_spin = _spin(row, "Level", 1, DB.MAX_DEPTH)
			var row2 := UI.hbox(6)
			box.add_child(row2)
			cost_lbl = UI.label("", 14)
			row2.add_child(UI.expand(cost_lbl))
			row2.add_child(UI.button("Start Search", _rescue))
			lv_spin.value_changed.connect(func(_v): _update_cost())
			_update_cost()
			var lost := []
			for nm in Game.roster:
				var c: Dictionary = Game.roster[nm]
				if not c["alive"] and int(c["loc"][0]) > 0:
					lost.append(Lang.t("%s (niveau %d)") % [nm, int(c["loc"][0])])
			if not lost.is_empty():
				box.add_child(UI.wrap_label(Lang.t("Savnet: ") + ", ".join(lost), 13, UI.DIM))
		"grab":
			box.add_child(UI.wrap_label(Lang.t("Tag et lig med fra lighuset – fx for at genoplive det med ")
				+ Lang.t("en besværgelse."), 13))
			var any := false
			for nm in Game.roster:
				var c: Dictionary = Game.roster[nm]
				if not c["alive"] and not Game.in_party(nm) and int(c["loc"][0]) == 0 \
						and not Game.is_carried(nm):
					any = true
					var line := UI.hbox(8)
					box.add_child(line)
					line.add_child(UI.expand(UI.label(String(nm), 14)))
					line.add_child(UI.button("Grab", _grab.bind(String(nm))))
			if not any:
				box.add_child(UI.label(Lang.t("Der ligger ingen i lighuset."), 14))


func _spin(row: HBoxContainer, title: String, lo: int, hi: int) -> SpinBox:
	row.add_child(UI.label(title, 14))
	var sp := SpinBox.new()
	sp.min_value = lo
	sp.max_value = hi
	sp.value = lo
	row.add_child(sp)
	return sp


func _update_cost() -> void:
	cost_lbl.text = "Cost will be %s to search." % Game.fmt(Game.rescue_cost(int(lv_spin.value)))


func _raise(c: Dictionary) -> void:
	var res := Game.morgue_raise(c, _payer())
	if c["alive"]:
		Sound.play("RAISE")
	Game.save_game()
	_refresh()
	say(res)


func _rescue() -> void:
	if who_names.is_empty():
		return
	var nm := String(who_names[clampi(who_opt.selected, 0, who_names.size() - 1)])
	var res := Game.hire_rescuers(nm, int(x_spin.value), int(y_spin.value), int(lv_spin.value), _payer())
	Game.save_game()
	_refresh()
	say(res)


func _grab(nm: String) -> void:
	if Game.party_dead():
		say(Lang.t("En død kan ikke bære nogen."))
		return
	var res := Game.pick_up(nm)
	# Save right away: the body has moved from the morgue to the one carrying it.
	Game.save_game()
	_refresh()
	say(res)


# --- Controller (PadBuilding) -----------------------------------------------------------

var _pad_who := 0
var _pad_xyl := [1, 1, 1]


func pad_tabs() -> Array:
	return [["raise", "Raise Character"], ["rescue", "Hire Rescuers"], ["grab", "Grab Body"]]


func _pad_names() -> Array:
	var out := []
	for nm in Game.roster:
		if String(nm) != String(_payer().get("name", "")):
			out.append(String(nm))
	return out


func pad_rows(tab: String) -> Array:
	var out := []
	var payer := _payer()
	match tab:
		"raise":
			for pc in Game.alive_members():
				var cc := Game.carried_companion(pc)
				if not cc.is_empty():
					out.append({"text": "%s (carried by %s)" % [Game.comp_name(cc), pc["name"]], "pc": pc,
						"sub": Game.fmt(Game.companion_raise_cost(cc))})
			for c in _dead_here():
				var own := String(c["name"]) == String(payer.get("name", ""))
				var cost := Game.morgue_fee(c) if own else Game.raise_cost(c)
				var why := Game.raise_refusal(c, "morgue")
				out.append({"text": String(c["name"]), "c": c, "dim": why != "",
					"sub": "guild pays" if cost == 0 else Game.fmt(cost)})
		"rescue":
			var names := _pad_names()
			var who := String(names[clampi(_pad_who, 0, names.size() - 1)]) if not names.is_empty() else "-"
			out.append({"text": tr("Character's Name?"), "sub": who, "key": "who",
				"adjust": func(d: int): _pad_who = posmod(_pad_who + d, maxi(1, names.size()))})
			var lims := [30, 30, DB.MAX_DEPTH]
			for k in 3:
				var kk := k
				out.append({"text": ["X", "Y", "Level"][k], "sub": str(_pad_xyl[k]), "key": "xyl%d" % k,
					"adjust": func(d: int): _pad_xyl[kk] = clampi(int(_pad_xyl[kk]) + d, 1, int(lims[kk]))})
			out.append({"text": "Start Search", "sub": Game.fmt(Game.rescue_cost(int(_pad_xyl[2]))), "key": "go"})
		"grab":
			for nm in Game.roster:
				var c: Dictionary = Game.roster[nm]
				if not c["alive"] and not Game.in_party(nm) and int(c["loc"][0]) == 0 and not Game.is_carried(nm):
					out.append({"text": String(nm), "nm": String(nm)})
	return out


func pad_detail(tab: String, r: Dictionary) -> String:
	var payer := _payer()
	var head := Lang.t("%s betaler (%s guld på sig, %s i banken).") % [payer.get("name", "?"),
		Game.fmt(int(payer.get("gold", 0))), Game.fmt(int(payer.get("bank_gold", 0)))] + "\n\n"
	match tab:
		"raise":
			if r.is_empty():
				return head + "No characters to resurrect!"
			if r.has("pc"):
				var cc := Game.carried_companion(r["pc"])
				return head + "%s – chance of success is %d%%" % [Game.comp_name(cc), mini(98, 75 + int(cc.get("con", 10)))]
			var c: Dictionary = r["c"]
			var own := String(c["name"]) == String(payer.get("name", ""))
			var why := Game.raise_refusal(c, "morgue")
			if why != "":
				return head + "%s – %s" % [c["name"], why]
			if not own and not Game.pending_raise(c).is_empty():
				return head + "%s – Raise already cast on Character!" % c["name"]
			return head + "%s – chance of success is %d%%" % [c["name"], Game.raise_chance(c, 0 if own else -1)]
		"rescue":
			var lost := []
			for nm in Game.roster:
				var c: Dictionary = Game.roster[nm]
				if not c["alive"] and int(c["loc"][0]) > 0:
					lost.append(Lang.t("%s (niveau %d)") % [nm, int(c["loc"][0])])
			return Lang.t("Vi skal have rigtige koordinater (X,Y,niveau), før vi kan sende redningsfolk af sted! De står øverst i vinduet i dybet.") \
				+ ("\n\n" + Lang.t("Savnet: ") + ", ".join(lost) if not lost.is_empty() else "")
		"grab":
			if r.is_empty():
				return Lang.t("Der ligger ingen i lighuset.")
			return Lang.t("Tag et lig med fra lighuset – fx for at genoplive det med ") + Lang.t("en besværgelse.")
	return ""


func pad_actions(tab: String, r: Dictionary) -> Array:
	if r.is_empty():
		return []
	match tab:
		"raise":
			if r.has("pc"):
				var pc: Dictionary = r["pc"]
				return [["A", "Raise", func():
					say(Game.raise_companion(pc, _payer()))
					Game.save_game()]]
			if r.get("dim", false):
				return []
			return [["A", "Raise", _raise.bind(r["c"])]]
		"rescue":
			if String(r.get("key", "")) != "go":
				return []
			return [["A", "Start Search", func():
				var names := _pad_names()
				if names.is_empty():
					return
				var res := Game.hire_rescuers(String(names[clampi(_pad_who, 0, names.size() - 1)]),
					int(_pad_xyl[0]), int(_pad_xyl[1]), int(_pad_xyl[2]), _payer())
				Game.save_game()
				say(res)]]
		"grab":
			return [["A", "Grab", _grab.bind(String(r["nm"]))]]
	return []


func pad_back() -> bool:
	if Game.party_dead():
		_exit()
		return true
	return false


func pad_message() -> String:
	return msg_label.text

class_name PadSheet
extends Control
## Karakterark og taske i controller-layoutet (dybet og byen), bygget som bygningerne
## (PadBuilding): faner med LB/RB, en liste til venstre, detaljer til højre og knapperne nederst.
## Anden karakter med LT/RT, B eller L3 lukker. Handlingerne er de samme som i Sheets
## (Use/Wear, Drop, Give to, Set Buffer, Cast), men valg sker i listen i stedet for i menuer.

const TABS := [["items", "Bag"], ["spells", "Spells"], ["stats", "Stats"], ["buffers", "Buffers"],
	["resist", "Resist."], ["guild", "Guild"], ["char", "Char"], ["look", "Look"], ["comp", "Companions"]]

var sheets: Sheets
var cur := "items"
var pad: PadBuilding
## Et valg, der venter (Give to, Set Buffer, Drop?): {title, info, options: [[tekst, Callable]]}.
var _pick := {}
var _msg := ""


func setup(s: Sheets) -> void:
	sheets = s
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.015, 0.01, 0.9)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.set_meta("pad_hidden", true)
	add_child(bg)
	# Sheets' egne vinduer bruges ikke her; deres beskeder går stadig til skærmens log.
	visible = false


func _ensure_pad() -> void:
	if pad != null:
		return
	pad = PadBuilding.new()
	pad.focus_mode = Control.FOCUS_ALL   # så main.gd har noget at markere, mens arket er åbent
	add_child(pad)
	pad.setup(self, _title(), "")
	pad.offset_bottom = -6


func _title() -> String:
	var c := Game.active_char()
	if not c.has("name"):
		return ""
	return "%s   ·   %s %s %d" % [c["name"], DB.RACES[c["race"]]["name"], DB.GUILDS[c["guild"]]["name"], int(c["level"])]


func open() -> void:
	visible = true
	_pick = {}
	_msg = ""
	_ensure_pad()
	refresh()


func close() -> void:
	visible = false
	_pick = {}


func focus_first() -> void:
	if pad != null and visible:
		pad.grab_focus()


func first_focus() -> Control:
	return pad if visible else null


## Efter en handling (fx en eliksir i kamp).
func update() -> void:
	if visible and pad != null:
		pad.refresh()


## Efter LT/RT: anden karakter.
func refresh() -> void:
	if not visible or pad == null:
		return
	_pick = {}
	pad.title_lbl.text = _title()
	pad.refresh()


func step_tab(d: int) -> void:
	_ensure_pad()
	pad.step_tab(d)


## Er et valg åbent? Så tager B det i stedet for at lukke arket.
func busy() -> bool:
	return not _pick.is_empty()


## Knapperne tages af PadBuilding; skærmen tager selv L3 og LT/RT.
func handle(_event: InputEvent) -> bool:
	return false


func _say(t: String) -> void:
	if t == "":
		return
	_msg = t
	if sheets != null and sheets.say_fn.is_valid():
		sheets.say_fn.call(t)


func _changed() -> void:
	Game.save_game()
	if sheets != null and sheets.changed_fn.is_valid():
		sheets.changed_fn.call()


# --- PadBuilding-værten ------------------------------------------------------

func pad_no_chars() -> void:
	pass   # LT/RT vises af vores egne knapper nedenfor


func pad_tab_icon(_id: String) -> Texture2D:
	return null


func pad_message() -> String:
	return _msg


func pad_back() -> bool:
	if not _pick.is_empty():
		_pick = {}
		return true
	var scr := get_parent()
	while scr != null and not scr.has_method("_pad_toggle_sheet"):
		scr = scr.get_parent()
	if scr != null:
		scr.call("_pad_toggle_sheet")
	return true


func pad_back_text() -> String:
	return "Cancel" if not _pick.is_empty() else "Close"


func pad_tabs() -> Array:
	var out := []
	for e in TABS:
		out.append([e[0], String(e[1])])
	return out


func pad_rows(tab: String) -> Array:
	cur = tab
	var c := Game.active_char()
	if not c.has("name"):
		return []
	if not _pick.is_empty():
		var out := []
		var opts: Array = _pick["options"]
		for i in opts.size():
			out.append({"text": String(opts[i][0]), "key": "pick%d" % i, "pick": i})
		return out
	match tab:
		"items":
			return _item_rows(c)
		"spells":
			return _spell_rows(c)
		"buffers":
			return _buffer_rows(c)
		"comp":
			var out := []
			var comps: Array = c.get("companions", [])
			for i in comps.size():
				var m: Dictionary = comps[i]
				out.append({"text": "%d. %s" % [i + 1, Game.comp_name(m)], "key": "c%d" % i, "comp": i,
					"sub": "%d/%d" % [int(m["hp"]), int(m["max_hp"])], "icon_fn": MordorPics.monster_texture.bind(m)})
			return out
	return _info_rows(tab, c)


# --- Taske ---------------------------------------------------------------------

func _item_rows(c: Dictionary) -> Array:
	var out := []
	for slot in DB.SLOTS:
		var id := String(c.get(slot, ""))
		if id == "":
			continue
		var wl := Game.worn_id_level(c, slot)
		var nm := String(DB.ITEMS[id]["name"]) if wl >= 3 else Game.label_for_level(id, wl)
		var chs := ""
		if Game.full_charges(id) > 0 and wl >= 3:
			chs = " [%d]" % int(c.get("eqch", {}).get(slot, Game.full_charges(id)))
		var cursed := bool(c.get("cursed", {}).get(slot, false))
		out.append({"text": nm + chs, "key": "slot:" + slot, "kind": "slot", "slot": slot, "id": id, "wl": wl,
			"sub": Lang.t("Forbandet") if cursed else Lang.t("Båret"),
			"col": Color(1.0, 0.6, 0.5) if cursed else Color(1.0, 0.86, 0.55),
			"icon_fn": MordorPics.item_icon.bind(id, wl < 2)})
	var pack: Array = c["bag"]
	for k in pack.size():
		var id := String(pack[k])
		var lv := Game.id_level_at(c, k)
		var nm := String(DB.ITEMS[id]["name"]) if lv >= 3 else Game.label_for_level(id, lv)
		out.append({"text": nm + Game.charge_suffix(c, k), "key": "bag:%d:%s" % [k, id], "kind": "bag", "id": id,
			"k": k, "lv": lv, "icon_fn": MordorPics.item_icon.bind(id, lv < 2)})
	return out


## Sheets' handlinger læser den valgte linje i item_list; her får de en lille liste med netop
## den linje, så Use/Wear og Take off opfører sig præcis som med musen.
func _sheets_item(r: Dictionary) -> void:
	sheets.item_list = ItemList.new()
	sheets.item_list.add_item("x")
	sheets.item_list.select(0)
	var row := {"kind": String(r["kind"]), "id": String(r["id"])}
	if r.has("k"):
		row["k"] = int(r["k"])
	if r.has("slot"):
		row["slot"] = String(r["slot"])
	sheets.item_rows = [row]


func _item_actions(c: Dictionary, r: Dictionary) -> Array:
	var out := []
	var id := String(r["id"])
	if String(r["kind"]) == "slot":
		out.append(["A", "Take off", func():
			_sheets_item(r)
			sheets.call("_item_equip")])
		if Game.item_spell(id) != "":
			out.append(["Y", "Use", func():
				_sheets_item(r)
				sheets.call("_item_use")])
	else:
		var lab := "Wear" if Game.item_slot(id) != "" and Game.item_spell(id) == "" else "Use"
		out.append(["A", lab, func():
			_sheets_item(r)
			sheets.call("_item_use")])
		var others: Array = Game.party.filter(func(pc): return pc != c)
		if not others.is_empty():
			out.append(["Y", "Give to…", func(): _pick_give(c, r, others)])
		out.append(["R3", "Drop", func(): _pick_drop(c, r)])
	if bool(sheets.call("_bufferable", id)):
		out.append(["X", "Set buffer…", func(): _pick_buffer(c, "item", id, Game.item_label(id))])
	return out


func _pick_give(c: Dictionary, r: Dictionary, others: Array) -> void:
	var opts := []
	for pc in others:
		var to: Dictionary = pc
		opts.append([String(to["name"]), func():
			_say(ItemDrag.give(ItemDrag.payload(c, int(r["k"])), to, sheets.give_check))
			_changed()])
	_pick = {"title": Lang.t("Giv %s til hvem?") % String(r["text"]), "options": opts}


func _pick_drop(c: Dictionary, r: Dictionary) -> void:
	_pick = {"title": Lang.t("Smid %s væk? Den er væk for altid.") % String(r["text"]), "options": [
		[Lang.t("Nej, behold den"), func(): pass],
		[Lang.t("Ja, smid den væk"), func():
			if Game.is_paralyzed(c):
				_say(Lang.t("%s er lammet og kan ikke røre sine ting.") % c["name"])
				return
			sheets.call("_do_drop", c, int(r["k"]), String(r["id"]))]]}


func _pick_let_go(c: Dictionary, m: Dictionary, attack: bool) -> void:
	var title := Lang.t("Angrib %s?" if attack else "Slip %s fri?") % Game.comp_name(m)
	if not attack and sheets.release_risky(m):
		title += "\n" + Lang.msg(Sheets.RELEASE_WARNING)
	_pick = {"title": title, "options": [
		[Lang.t("Nej, behold den"), func(): pass],
		[Lang.t("Ja, angrib den" if attack else "Ja, slip den fri"), func(): sheets.let_go(c, m, attack)]]}


func _pick_buffer(c: Dictionary, kind: String, id: String, label: String) -> void:
	var opts := []
	for i in Game.BUFFER_COUNT:
		var n := i
		var txt := Game.buffer_text(c, i)
		opts.append(["%s. %s" % [str(i + 1) if i < 9 else "0", txt if txt != "" else "(Nothing)"], func():
			Game.set_buffer(c, n, kind, id)
			_say(Lang.t("%s ligger nu på buffer %d hos %s.") % [label, n + 1, c["name"]])
			_changed()])
	_pick = {"title": Lang.t("Hvilken buffer skal %s ligge på?") % label, "options": opts}


# --- Besværgelser ----------------------------------------------------------------

func _spell_rows(c: Dictionary) -> Array:
	var out := []
	for sid in Game.spells_for(c):
		var sp: Dictionary = DB.SPELLS[sid]
		var bi := Game.buffer_index(c, "spell", sid)
		var tag := ("[%s] " % (str(bi + 1) if bi < 9 else "0")) if bi >= 0 else ""
		out.append({"text": tag + String(sp["name"]), "key": "sp:" + String(sid), "sid": String(sid),
			"sub": "%d MP" % Game.spell_cost(c, sp),
			"icon_fn": MordorPics.spell_icon.bind(String(sid)) if MordorPics.has_spell_icons() else Callable()})
	return out


static func _spell_detail(c: Dictionary, sid: String) -> String:
	var sp: Dictionary = DB.SPELLS[sid]
	var mc := int(sp.get("mclass", -1))
	var kind := String(sp.get("type", ""))
	return "[b]%s[/b]\n\nClass: %s\nPoints: %d (you have %d)\nLevel: %d\n\n%s" % [sp["name"],
		Sheets.school_name(mc),
		Game.spell_cost(c, sp), int(c["mp"]), int(sp.get("level", 1)),
		"COMBAT Spell." if kind in ["dmg_one", "dmg_all", "banish"] else "NON-COMBAT Spell."]


# --- Buffers ---------------------------------------------------------------------

func _buffer_rows(c: Dictionary) -> Array:
	var out := []
	for i in Game.BUFFER_COUNT:
		var txt := Game.buffer_text(c, i)
		out.append({"text": "%s. %s" % [str(i + 1) if i < 9 else "0", txt if txt != "" else "(Nothing)"],
			"key": "b%d" % i, "buf": i, "dim": txt == ""})
	return out


# --- Stats, Resist., Guild, Char og Look: Sheets' egne linjer, læst som rækker ----

func _info_rows(tab: String, c: Dictionary) -> Array:
	var s := Sheets.new()
	s.char_box = UI.vbox(2)
	match tab:
		"stats":
			s.call("_tab_stats", c)
		"resist":
			s.call("_tab_resist", c)
		"guild":
			s.call("_tab_guild", c)
		"char":
			s.call("_tab_char", c)
		"look":
			s.call("_tab_look")
	var box: Control = s.char_box
	s.free()
	var out := []
	if tab == "stats":
		out.append({"text": Lang.t("Portræt"), "key": "portrait", "sub": "◀▶",
			"adjust": func(d: int):
				c["portrait"] = MordorPics.step_portrait(MordorPics.portrait_of(c), d)
				Game.save_game()
				if pad != null:
					pad.call_deferred("refresh")})
	_states = []
	_collect(box, out)
	box.free()
	# Tilstande (fx See Invisible, Poisoned) i deres eget afsnit i stedet for efter en evne.
	if not _states.is_empty():
		out.append({"text": Lang.t("Tilstande"), "col": UI.SKIN_TITLE})
		for st in _states:
			out.append({"text": String(st), "col": Color(1.0, 0.45, 0.35)})
	for i in out.size():
		if not (out[i] as Dictionary).has("key"):
			out[i]["key"] = "%s%d" % [tab, i]
	return out


var _states: Array = []


func _texts(n: Node, acc: Array) -> void:
	if n is TextureRect:
		return   # portrættet (og dets "No portrait")
	if n is Label and n.has_meta("pad_state"):
		var t0 := (n as Label).text.strip_edges()
		if t0 != "":
			_states.append(Lang.msg(t0))
		return
	if n is Label:
		var t := (n as Label).text.strip_edges()
		if t != "":
			acc.append(Lang.msg(t))
	elif n is LineEdit:
		var t := (n as LineEdit).text.strip_edges()
		if t != "":
			acc.append(t)
	for ch in n.get_children():
		_texts(ch, acc)


func _collect(n: Node, out: Array) -> void:
	for ch in n.get_children():
		if ch is HSeparator or ch is TextureRect:
			continue
		if ch is VBoxContainer:
			_collect(ch, out)
			continue
		var acc := []
		_texts(ch, acc)
		if acc.is_empty():
			continue
		var head := ch is Label and acc.size() == 1 and not (ch as Label).text.begins_with(" ")
		var r := {"text": String(acc[0]), "sub": "  ".join(acc.slice(1))}
		if head:
			r["col"] = UI.SKIN_TITLE
		if ch.has_meta("stat"):
			r["stat"] = String(ch.get_meta("stat"))
		out.append(r)


# --- Detaljer og knapper -----------------------------------------------------------

func pad_detail(tab: String, r: Dictionary) -> Variant:
	var c := Game.active_char()
	if not _pick.is_empty():
		return "[b]%s[/b]" % String(_pick["title"])
	if r.is_empty() or not c.has("name"):
		return ""
	match tab:
		"items":
			var known := int(r.get("lv", r.get("wl", 3))) >= 3
			return PadBuilding.item_card(String(r["id"]), known, int(r.get("lv", r.get("wl", -1))))
		"spells":
			return _spell_detail(c, String(r["sid"]))
		"buffers":
			return Lang.t("Skub venstre pind i dybet for at åbne hjulet med dine buffers, og slip pinden på den, du vil bruge.") + "\n\n" \
				+ Lang.t("Læg ting og besværgelser på en buffer med X under Bag og Spells. R3 tømmer bufferen her.")
		"comp":
			var comps: Array = c.get("companions", [])
			var i := int(r["comp"])
			if i < comps.size():
				var m: Dictionary = comps[i]
				return "[b]%s[/b]\n\nLP %d/%d\n\n%s" % [Game.comp_name(m), int(m["hp"]), int(m["max_hp"]),
					Lang.t("Tryk A for at se mere om ledsageren.")]
	if String(r.get("key", "")) == "portrait":
		var v := UI.vbox(10)
		var pic := TextureRect.new()
		pic.texture = MordorPics.portrait(MordorPics.portrait_of(c))
		pic.custom_minimum_size = Vector2(220, 220)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(pic)
		var l := UI.label(Lang.t("Skift portræt med ◀▶."), 17, PadHud.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		return v
	if r.has("stat"):
		return "[b]%s[/b]\n\n%s" % [Lang.msg(String(Sheets.STAT_EN[r["stat"]])), Game.stat_detail(c, String(r["stat"]))]
	return "[b]%s[/b]\n%s" % [String(r.get("text", "")), String(r.get("sub", ""))]


func pad_actions(tab: String, r: Dictionary) -> Array:
	var c := Game.active_char()
	if not _pick.is_empty():
		if r.is_empty():
			return []
		var opt: Array = (_pick["options"] as Array)[int(r["pick"])]
		var cb: Callable = opt[1]
		return [["A", "Choose", func():
			_pick = {}
			cb.call()]]
	if r.is_empty() or not c.has("name"):
		return []
	match tab:
		"items":
			return _item_actions(c, r)
		"spells":
			var sid := String(r["sid"])
			return [["A", "Cast", func():
				sheets.spell_list = ItemList.new()
				sheets.spell_list.add_item("x")
				sheets.spell_list.select(0)
				sheets.spell_rows = [sid]
				sheets.call("_spell_cast")],
				["X", "Set buffer…", func(): _pick_buffer(c, "spell", sid, String(DB.SPELLS[sid]["name"]))]]
		"buffers":
			if bool(r.get("dim", false)):
				return []
			var n := int(r["buf"])
			return [["R3", "Clear", func():
				Game.clear_buffer(c, n)
				_changed()]]
		"comp":
			var comps: Array = c.get("companions", [])
			var i := int(r["comp"])
			if i < comps.size():
				var m: Dictionary = comps[i]
				var acts := [["A", "Info", func(): sheets.show_companion(c, m)]]
				if sheets.can_attack(c, m):
					acts.append(["X", "Attack", func(): _pick_let_go(c, m, true)])
				acts.append(["R3", "Release", func(): _pick_let_go(c, m, false)])
				return acts
	return []

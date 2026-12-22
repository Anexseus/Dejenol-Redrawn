class_name PadSheet
extends Control
## Character sheet and bag in the controller layout (the dungeon and town), built like the buildings
## (PadBuilding): tabs with LB/RB, a list on the left, details on the right and the buttons at the bottom.
## Other character with LT/RT, B or L3 closes. The actions are the same as in Sheets
## (Use/Wear, Drop, Give to, Set Buffer, Cast), but choices are made in the list instead of in menus.
## The Character tab is one full-width page with what the mouse sheet spreads over Stats, Resist.,
## Guild and Char. Name, race, guild, level, gold, hits and mana are left out there, because the
## title and the party card under the sheet always show them. So does Look, which has no tab here.

const TABS := [["items", "Bag"], ["char", "Character"], ["spells", "Spells"], ["buffers", "Buffers"],
	["comp", "Companions"]]

const VALUE := Color(1.0, 0.83, 0.42)
const GOOD := Color(0.55, 0.9, 0.45)
const BAD := Color(1.0, 0.5, 0.4)

var sheets: Sheets
var cur := "items"
var pad: PadBuilding
## A pending choice (Give to, Set Buffer, Drop?): {title, info, options: [[text, Callable]]}.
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
	# Sheets' own windows are not used here; their messages still go to the screen's log.
	visible = false


func _ensure_pad() -> void:
	if pad != null:
		return
	pad = PadBuilding.new()
	pad.focus_mode = Control.FOCUS_ALL   # so main.gd has something to highlight while the sheet is open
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


## After an action (for example a potion in combat).
func update() -> void:
	if visible and pad != null:
		pad.refresh()


## After LT/RT: another character.
func refresh() -> void:
	if not visible or pad == null:
		return
	_pick = {}
	pad.title_lbl.text = _title()
	pad.refresh()


func step_tab(d: int) -> void:
	_ensure_pad()
	pad.step_tab(d)


## Is a choice open? Then B takes it instead of closing the sheet.
func busy() -> bool:
	return not _pick.is_empty()


## The buttons are handled by PadBuilding; the screen handles L3 and LT/RT itself.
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


# --- The PadBuilding host ------------------------------------------------------

func pad_no_chars() -> void:
	pass   # LT/RT are shown by our own buttons below


func pad_tab_icon(_id: String) -> Texture2D:
	return null


func pad_message() -> String:
	return _msg


func pad_back() -> bool:
	if not _pick.is_empty():
		_close_pick()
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


## The bag: what is worn, and what is only carried.
func pad_sections(tab: String) -> Array:
	if tab != "items" or not _pick.is_empty() or not Game.active_char().has("name"):
		return []
	return [["worn", Lang.t("Båret")], ["bag", Lang.t("I tasken")]]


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
	return []


# --- Bag ---------------------------------------------------------------------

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
			"section": "worn", "sub": Lang.t("Forbandet") if cursed else "",
			"col": Color(1.0, 0.6, 0.5) if cursed else Color(1.0, 0.86, 0.55),
			"icon_fn": MordorPics.item_icon.bind(id, wl < 2)})
	var pack: Array = c["bag"]
	for k in pack.size():
		var id := String(pack[k])
		var lv := Game.id_level_at(c, k)
		var nm := String(DB.ITEMS[id]["name"]) if lv >= 3 else Game.label_for_level(id, lv)
		out.append({"text": nm + Game.charge_suffix(c, k), "key": "bag:%d:%s" % [k, id], "kind": "bag", "id": id,
			"section": "bag", "k": k, "lv": lv, "icon_fn": MordorPics.item_icon.bind(id, lv < 2)})
	return out


## Sheets' actions read the selected line in item_list; here they get a small list with just
## that line, so Use/Wear and Take off behave exactly as with the mouse.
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


## Shows a choice in place of the list. It starts on the first answer (the harmless one when it is a
## question), not on the row number that was marked in the list.
var _pick_from := 0


func _open_pick(pick: Dictionary, at := 0) -> void:
	_pick_from = pad.sel
	_pick = pick
	pad.rows = []
	pad.sel = at


## Back to the list, with the same row marked as before.
func _close_pick() -> void:
	_pick = {}
	pad.rows = []
	pad.sel = _pick_from


func _pick_give(c: Dictionary, r: Dictionary, others: Array) -> void:
	var opts := []
	for pc in others:
		var to: Dictionary = pc
		opts.append([String(to["name"]), func():
			_say(ItemDrag.give(ItemDrag.payload(c, int(r["k"])), to, sheets.give_check))
			_changed()])
	_open_pick({"title": Lang.t("Giv %s til hvem?") % String(r["text"]), "options": opts})


func _pick_drop(c: Dictionary, r: Dictionary) -> void:
	_open_pick({"title": Lang.t("Smid %s væk? Den er væk for altid.") % String(r["text"]), "options": [
		[Lang.t("Nej, behold den"), func(): pass],
		[Lang.t("Ja, smid den væk"), func():
			if Game.is_paralyzed(c):
				_say(Lang.t("%s er lammet og kan ikke røre sine ting.") % c["name"])
				return
			sheets.call("_do_drop", c, int(r["k"]), String(r["id"]))]]})


func _pick_let_go(c: Dictionary, m: Dictionary, attack: bool) -> void:
	var title := Lang.t("Angrib %s?" if attack else "Slip %s fri?") % Game.comp_name(m)
	if not attack and sheets.release_risky(m):
		title += "\n" + Lang.msg(Sheets.RELEASE_WARNING)
	_open_pick({"title": title, "options": [
		[Lang.t("Nej, behold den"), func(): pass],
		[Lang.t("Ja, angrib den" if attack else "Ja, slip den fri"), func(): sheets.let_go(c, m, attack)]]})


func _pick_buffer(c: Dictionary, kind: String, id: String, label: String) -> void:
	var opts := []
	for i in Game.BUFFER_COUNT:
		var n := i
		var txt := Game.buffer_text(c, i)
		opts.append(["%s. %s" % [str(i + 1) if i < 9 else "0", txt if txt != "" else Lang.msg("(Nothing)")], func():
			Game.set_buffer(c, n, kind, id)
			_say(Lang.t("%s ligger nu på buffer %d hos %s.") % [label, n + 1, c["name"]])
			_changed()])
	_open_pick({"title": Lang.t("Hvilken buffer skal %s ligge på?") % label, "options": opts})


# --- Spells ----------------------------------------------------------------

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
		out.append({"text": "%s. %s" % [str(i + 1) if i < 9 else "0", txt if txt != "" else Lang.msg("(Nothing)")],
			"key": "b%d" % i, "buf": i, "dim": txt == ""})
	return out


# --- The Character page -----------------------------------------------------------

func pad_row_h() -> int:
	return 38


func pad_page(tab: String) -> Control:
	var c := Game.active_char()
	if tab != "char" or not _pick.is_empty() or not c.has("name"):
		return null
	var h := UI.hbox(36)
	for fill in [_page_who, _page_stats, _page_resist, _page_deeds]:
		var v := UI.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = 1.0
		v.custom_minimum_size.x = 200   # equal columns, whatever the longest text is
		h.add_child(v)
		fill.call(v, c)
	return h


func _label(text: String, size: int, col: Color) -> Label:
	var l := UI.label(Lang.msg(text), size, col)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


func _head(v: VBoxContainer, text: String) -> void:
	if v.get_child_count() > 0:
		var g := Control.new()
		g.custom_minimum_size.y = 8
		v.add_child(g)
	v.add_child(_label(text, 18, UI.SKIN_TITLE))


func _line(v: VBoxContainer, text: String, value: String, col: Color = VALUE) -> Control:
	var r := UI.hbox(8)
	var a := _label(text, 16, PadHud.TEXT)
	a.clip_text = true
	a.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	r.add_child(UI.expand(a))
	r.add_child(_label(value, 16, col))
	v.add_child(r)
	return r


func _wrap(v: VBoxContainer, text: String, col: Color = PadHud.TEXT) -> void:
	var l := _label(text, 16, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)


func _page_who(v: VBoxContainer, c: Dictionary) -> void:
	var tex := MordorPics.portrait(MordorPics.portrait_of(c))
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.custom_minimum_size = Vector2(0, 170)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		v.add_child(pic)
	_line(v, "Sex", "Female" if String(c.get("gender", "m")) == "f" else "Male")
	_line(v, "Alignment", Game.align_name(c))
	_line(v, "Age", str(c.get("age", 18)))
	if String(c.get("carrying", "")) != "":
		_line(v, "Carrying", String(c["carrying"]))
	elif not Game.carried_companion(c).is_empty():
		_line(v, "Carrying", Game.comp_name(Game.carried_companion(c)))
	var states: Array = Game.states_of(c).filter(func(t): return String(t) != "")
	if not c["alive"]:
		states.push_front(Game.status_text(c))
	if not states.is_empty():
		_head(v, Lang.t("Tilstande"))
		_wrap(v, ", ".join(states.map(func(t): return Lang.msg(String(t)))), BAD)


func _page_stats(v: VBoxContainer, c: Dictionary) -> void:
	_head(v, "Stats")
	var geared := false
	for k in DB.STATS:
		var bonus := Game.gear_bonus(c, k)
		geared = geared or bonus != 0
		var r := _line(v, String(Sheets.STAT_EN.get(k, k)), Game.stat_text(c, k),
			VALUE if bonus == 0 else (GOOD if bonus > 0 else BAD))
		r.set_meta("stat", k)
	if geared:
		v.add_child(_label(Lang.t("(+/-) kommer fra dit udstyr"), 14, PadHud.DIM))
	_line(v, "Att/Def", "%d/%d" % [Game.char_atk(c), Game.char_def(c)])
	_head(v, "Guild Abilities")
	# With more than one guild, the best one counts, so say which it is.
	var many := (c.get("guild_levels", {}) as Dictionary).size() > 1
	for pair in [["Thieving", Game.THIEVING], ["Fighting", Game.FIGHTING], ["Perception", Game.PERCEPTION]]:
		var a := Game.ability(c, pair[1])
		var txt := "-"
		if int(a[0]) > 0:
			txt = "%d (%s)" % [a[0], Lang.msg(String(a[1]))] if many else str(a[0])
		_line(v, String(pair[0]), txt)
	_line(v, "Magical", str(Game.magic_skill(c)))


func _page_resist(v: VBoxContainer, c: Dictionary) -> void:
	_head(v, Lang.t("Modstand"))
	for i in Sheets.RESIST_NAMES.size():
		var n := Game.resist_of(c, i)
		_line(v, Sheets.resist_name(i), "%d%%" % n if n > 0 else "-", VALUE if n > 0 else PadHud.DIM)


func _page_deeds(v: VBoxContainer, c: Dictionary) -> void:
	_head(v, "Experience")
	_line(v, Lang.t("Nu"), Game.fmt(int(c["xp"])))
	_line(v, Lang.t("I alt"), Game.fmt(int(c.get("total_xp", c["xp"]))))
	_line(v, Lang.t("Drab"), Game.fmt(int(c.get("kills", 0))))
	_line(v, Lang.t("Dødsfald"), str(int(c.get("deaths", 0))))
	_line(v, "Day", str(Game.day))
	_head(v, "Quest")
	var q := Game.quest_text(c)
	_wrap(v, q if q != "" else "None")
	var levels: Dictionary = c.get("guild_levels", {})
	if levels.size() > 1:
		_head(v, "Guilds")
		var all := []
		for g in levels:
			var nm := String(DB.GUILDS[g]["name"]) if DB.GUILDS.has(g) else String(g)
			all.append("%s %d" % [Lang.msg(nm), int(c["level"]) if g == c["guild"] else int(levels[g])])
		_wrap(v, ", ".join(all))


## All portraits in the list, with the marked one shown on the right.
func _pick_portrait(c: Dictionary) -> void:
	var opts := []
	var cur_n := MordorPics.portrait_of(c)
	var at := 0
	for p in MordorPics.portrait_list():
		var n := int(p)
		if n == cur_n:
			at = opts.size()
		opts.append([MordorPics.portrait_name(n), func():
			c["portrait"] = n
			_changed(), n])
	_open_pick({"title": Lang.t("Portræt"), "options": opts}, at)


# --- Details and buttons -----------------------------------------------------------

func pad_detail(tab: String, r: Dictionary) -> Variant:
	var c := Game.active_char()
	if not _pick.is_empty():
		var opt: Array = _pick["options"][int(r["pick"])] if r.has("pick") else []
		if opt.size() > 2:   # a portrait
			return _big_picture(MordorPics.portrait(int(opt[2])))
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
			return _buffer_detail(c, int(r["buf"]))
		"comp":
			var comps: Array = c.get("companions", [])
			if int(r["comp"]) < comps.size():
				return _comp_detail(comps[int(r["comp"])])
	return ""


func _big_picture(tex: Texture2D) -> Control:
	var pic := TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return pic


## What lies on the buffer; how buffers work is only explained on an empty one.
func _buffer_detail(c: Dictionary, n: int) -> Variant:
	var e: Dictionary = Game.buffers_of(c)[n]
	var id := String(e.get("id", ""))
	if String(e.get("kind", "")) == "spell" and DB.SPELLS.has(id):
		return _spell_detail(c, id)
	if String(e.get("kind", "")) == "item" and DB.ITEMS.has(id):
		var lv := Game.id_level(id)
		var k := Game.bag_index(c, id)
		if k >= 0:
			lv = Game.id_level_at(c, k)
		else:
			for slot in DB.SLOTS:
				if String(c.get(slot, "")) == id:
					lv = Game.worn_id_level(c, slot)
		return PadBuilding.item_card(id, lv >= 3, lv)
	return Lang.t("Skub venstre pind i dybet for at åbne hjulet med dine buffere, og slip pinden på den, du vil bruge.") + "\n\n" \
		+ Lang.t("Læg ting og besværgelser på en buffer med X under Taske og Besværgelser. R3 tømmer bufferen her.")


## Everything the mouse's companion window shows, so no extra window is needed.
func _comp_detail(m: Dictionary) -> Control:
	var v := UI.vbox(10)
	var top := UI.hbox(16)
	v.add_child(top)
	var tex := MordorPics.monster_texture(m)
	if tex != null:
		var pic := _big_picture(PadHud.cut_out(tex))
		pic.custom_minimum_size = Vector2(150, 150)
		top.add_child(pic)
	var facts := UI.vbox(1)
	top.add_child(UI.expand(facts))
	for f in sheets.companion_facts(m):
		if f[0] != "Name":   # marked in the list
			_line(facts, f[0], f[1], BAD if f[2] else VALUE)
	_wrap(v, Game.lib_monster_text(m))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(UI.expand(v))
	return sc


func pad_actions(tab: String, r: Dictionary) -> Array:
	var c := Game.active_char()
	if not _pick.is_empty():
		if r.is_empty():
			return []
		var opt: Array = (_pick["options"] as Array)[int(r["pick"])]
		var cb: Callable = opt[1]
		return [["A", "Choose", func():
			_close_pick()
			cb.call()]]
	if tab == "char" and c.has("name"):
		return [["A", "Change portrait", _pick_portrait.bind(c)]]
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
				var acts := []
				if sheets.can_attack(c, m):
					acts.append(["X", "Attack", func(): _pick_let_go(c, m, true)])
				acts.append(["R3", "Release", func(): _pick_let_go(c, m, false)])
				return acts
	return []

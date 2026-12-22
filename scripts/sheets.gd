class_name Sheets
extends Node
## The character window (Look, Buffers, Misc, Stats, Resist., Char, Guild) and
## Objects & Spells (Items, Spells, Companions). Used both in town and in the dungeon.

const RESIST_NAMES := ["Fire", "Cold", "Electrical", "Mind", "Disease", "Poison", "Magic", "Stone",
	"Paralysis", "Drain", "Acid"]
const SPELL_CLASSES := ["Fire", "Cold", "Electrical", "Mind", "Damage", "Element", "Kill", "Charm",
	"Bind", "Heal", "Movement", "Banish", "Dispell", "Resistant", "Visual", "Magical", "Location",
	"Protection"]
const RESIST_DA := ["Ild", "Kulde", "Elektricitet", "Sind", "Sygdom", "Gift", "Magi", "Sten",
	"Lammelse", "Dræn", "Syre"]
const SPELL_CLASSES_DA := ["Ild", "Kulde", "Elektricitet", "Sind", "Skade", "Element", "Drab", "Charme",
	"Binding", "Helbredelse", "Bevægelse", "Forvisning", "Fordrivelse", "Modstand", "Syn", "Magi", "Sted",
	"Beskyttelse"]


## A kind of resistance in the chosen language.
static func resist_name(i: int) -> String:
	if i < 0 or i >= RESIST_NAMES.size():
		return "-"
	return RESIST_DA[i] if Lang.lang() == "da" else RESIST_NAMES[i]


## A school of magic in the chosen language.
static func school_name(i: int) -> String:
	if i < 0 or i >= SPELL_CLASSES.size():
		return "-"
	return SPELL_CLASSES_DA[i] if Lang.lang() == "da" else SPELL_CLASSES[i]


const STAT_EN := {"str": "Strength", "int": "Intelligence", "wis": "Wisdom", "con": "Constitution",
	"cha": "Charisma", "dex": "Dexterity"}

var say_fn: Callable
## Called after a change, so the screen can update the rest (for example Party Information).
var changed_fn: Callable
## The dungeon: let_go_fn(character, companion, attack) -> bool. Not set in town, where a companion
## can be released without risk and cannot be attacked.
var let_go_fn: Callable
## In the dungeon: used for potions and spells (in combat they are queued for the next round).
var use_fn: Callable
## Called with the bag slot when you pick an item in the Items list (for example the store's sell box).
var select_fn: Callable
## May items be given away right now? Returns "" or a message (for example during combat).
var give_check: Callable
var tab := "stats"
var otab := "items"
var info_text := ""
## Item shown under Misc (Info in Items or in the General Store).
var info_item := ""
var char_win: PanelContainer
var obj_win: PanelContainer
var tab_rows: VBoxContainer
var char_box: VBoxContainer
var obj_tabs: HBoxContainer
var obj_box: VBoxContainer
var item_list: ItemList
var item_rows: Array = []
var spell_list: ItemList
var spell_rows: Array = []
var spell_class := -1


## Create the two windows. The caller places them and puts them on the screen.
func build() -> void:
	char_win = UI.window("")
	var cbody := UI.vbox(4)
	UI.window_body(char_win).add_child(cbody)
	tab_rows = UI.vbox(0)
	cbody.add_child(tab_rows)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cbody.add_child(UI.expand(scroll))
	char_box = UI.vbox(2)
	char_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(char_box)
	obj_win = UI.window("Objects & Spells")
	var obody := UI.vbox(4)
	UI.window_body(obj_win).add_child(obody)
	obj_tabs = UI.hbox(0)
	obody.add_child(obj_tabs)
	obj_box = UI.vbox(4)
	obody.add_child(UI.expand(obj_box))


func refresh() -> void:
	var c := _cur()
	if not c.has("name") or char_win == null:
		return
	UI.set_window_title(char_win, "\"%s\"" % c["name"])
	_refresh_tabs(c)
	_refresh_objects(c)


## Only the character window (used during combat, so the choice in the Items list is not reset).
func refresh_char() -> void:
	var c := _cur()
	if not c.has("name") or char_win == null:
		return
	UI.set_window_title(char_win, "\"%s\"" % c["name"])
	_refresh_tabs(c)


func _changed() -> void:
	refresh()
	if changed_fn.is_valid():
		changed_fn.call()


func _refresh_tabs(c: Dictionary) -> void:
	UI.clear(tab_rows)
	for names in [[["look", "Look"], ["buffers", "Buffers"], ["misc", "Misc"]],
			[["stats", "Stats"], ["resist", "Resist."], ["char", "Char"], ["guild", "Guild"]]]:
		var r := UI.hbox(0)
		tab_rows.add_child(r)
		for t in names:
			r.add_child(UI.tab_button(t[1], tab == t[0], _set_tab.bind(t[0])))
	UI.clear(char_box)
	match tab:
		"look":
			_tab_look()
		"buffers":
			_tab_buffers()
		"misc":
			if info_item != "" and DB.ITEMS.has(info_item):
				_tab_item(info_item)
			else:
				char_box.add_child(UI.wrap_label(info_text if info_text != "" else
					Lang.t("Vælg en ting eller besværgelse og tryk Info."), 14))
		"resist":
			_tab_resist(c)
		"char":
			_tab_char(c)
		"guild":
			_tab_guild(c)
		_:
			_tab_stats(c)


## The original's keys for tabs (fn1521): F2 Look, F3 Stats, F4 Resist, F6 Char, F7 Guild,
## F9 Buffers and Ctrl+L/B/M/S/R/C/G; Ctrl+I/P/O are Items, sPells and cOmpanions.
## True if the key was used.
func handle_key(k: InputEventKey) -> bool:
	if k.alt_pressed:
		return false
	var fkeys := {KEY_F2: "look", KEY_F3: "stats", KEY_F4: "resist", KEY_F6: "char", KEY_F7: "guild", KEY_F9: "buffers"}
	if not k.ctrl_pressed and fkeys.has(k.keycode):
		_set_tab(String(fkeys[k.keycode]))
		return true
	if not k.ctrl_pressed:
		return false
	var ckeys := {KEY_L: "look", KEY_B: "buffers", KEY_M: "misc", KEY_S: "stats", KEY_R: "resist", KEY_C: "char", KEY_G: "guild"}
	if ckeys.has(k.keycode):
		_set_tab(String(ckeys[k.keycode]))
		return true
	var okeys := {KEY_I: "items", KEY_P: "spells", KEY_O: "comp"}
	if okeys.has(k.keycode):
		_set_otab(String(okeys[k.keycode]))
		return true
	return false


func _set_tab(t: String) -> void:
	tab = t
	_changed()


func _center(text: String, size: int = 15) -> void:
	var l := UI.label(text, size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	char_box.add_child(l)


func _row(a: String, b: String, col: Color = UI.TEXT) -> void:
	var r := UI.row(a, b, 15, col)
	char_box.add_child(r)


## Writes a stat as "18 (+2)", coloured when equipment changes it, with the total in the tooltip.
func _show_stat(r: Control, v: Label, c: Dictionary, k: String) -> void:
	v.text = Game.stat_text(c, k)
	var bonus := Game.gear_bonus(c, k)
	if bonus != 0:
		v.add_theme_color_override("font_color", UI.GOOD if bonus > 0 else UI.BAD)
	r.tooltip_text = Game.stat_detail(c, k)
	r.tooltip_auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.set_meta("stat", k)


func _gap() -> void:
	var g := Control.new()
	g.custom_minimum_size.y = 6
	char_box.add_child(g)


func _tab_stats(c: Dictionary) -> void:
	var sex := "Male" if String(c.get("gender", "m")) == "m" else "Female"
	# The portrait (Mordor II's Character Sketch). Click for next, right-click for previous.
	var top := UI.hbox(8)
	char_box.add_child(top)
	var pic := TextureRect.new()
	pic.texture = MordorPics.portrait(MordorPics.portrait_of(c))
	pic.custom_minimum_size = Vector2(92, 92)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.tooltip_text = "Click: choose from all portraits   Right-click: previous   Middle-click: next"
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	# No frame: the race portraits have no background and fade out at the bottom.
	# With None a faint text is shown, so you can still click and pick one.
	var none_lbl := UI.label("No portrait", 13, UI.DIM)
	none_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	none_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	none_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	none_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	none_lbl.visible = pic.texture == null
	pic.add_child(none_lbl)
	pic.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb == null or not mb.pressed:
			return
		var set_pic := func(n: int):
			c["portrait"] = n
			if is_instance_valid(pic):
				pic.texture = MordorPics.portrait(n)
				none_lbl.visible = pic.texture == null
			Game.save_game()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			PortraitPicker.open(pic.get_tree().root, MordorPics.portrait_of(c), set_pic,
				String(c.get("race", "")), String(c.get("gender", "m")))
			return
		var step := -1 if mb.button_index == MOUSE_BUTTON_RIGHT else (1 if mb.button_index == MOUSE_BUTTON_MIDDLE else 0)
		if step == 0:
			return
		set_pic.call(MordorPics.step_portrait(MordorPics.portrait_of(c), step)))
	top.add_child(pic)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(tv)
	for t in ["%s %s (%s)" % [sex, DB.RACES[c["race"]]["name"], Game.align_name(c)],
			"%s (%d)" % [DB.GUILDS[c["guild"]]["name"], c["level"]]]:
		var l := UI.label(t, 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(l)
	var alone := UI.field("", 60)
	alone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	alone.text = "You are Alone" if Game.party.size() <= 1 else "Character %d of %d" % [
		Game.active + 1, Game.party.size()]
	char_box.add_child(alone)
	_gap()
	_row("Age", str(c.get("age", 18)))
	_gap()
	_row("Mana" if Lang.lang() == "da" else "Spells", "%d/%d" % [c["mp"], Game.max_mp_total(c)])
	_row("Spell Level", str(c["level"]))
	_gap()
	_row("Hits", "%d/%d" % [c["hp"], c["max_hp"]], UI.hp_color(c))
	_row("Att/Def", "%d/%d" % [Game.char_atk(c), Game.char_def(c)])
	_row("Experience", str(c["xp"]))
	_row("Gold", Game.fmt(int(c["gold"])))
	char_box.add_child(HSeparator.new())
	# As in the original: the states are shown in red next to the stats, each on its fixed line.
	var states := Game.states_of(c)
	for i in 7:
		var r := HBoxContainer.new()
		var nm := UI.label(String(STAT_EN.get(DB.STATS[i], DB.STATS[i])) if i < DB.STATS.size() else "", 15)
		nm.custom_minimum_size.x = 110
		r.add_child(nm)
		# The original (FRMCHAR1) only shows the sum; here the natural stat and the equipment's part are shown separately.
		var v := UI.label("", 15)
		v.custom_minimum_size.x = 64
		r.add_child(v)
		if i < DB.STATS.size():
			_show_stat(r, v, c, DB.STATS[i])
		var st := UI.label(String(states[i]), 15, Color(1, 0.1, 0.1))
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(st)
		if i < DB.STATS.size() or String(states[i]) != "":
			char_box.add_child(r)
	if not c["alive"]:
		_row("Status", Game.status_text(c), UI.BAD)
	if String(c.get("carrying", "")) != "":
		_row("Carrying", String(c["carrying"]))
	elif not Game.carried_companion(c).is_empty():
		_row("Carrying", Game.comp_name(Game.carried_companion(c)))


func _tab_resist(c: Dictionary) -> void:
	char_box.add_child(UI.label("Current Resistances", 15))
	_gap()
	var res: Array = DB.RACES[c["race"]].get("resist", [])
	for i in RESIST_NAMES.size():
		var v := Game.resist_of(c, i) if i < 12 else (int(res[i]) if i < res.size() else 0)
		_row("   " + resist_name(i), "%d%%" % v if v > 0 else "-")


func _tab_char(c: Dictionary) -> void:
	_row("Kills:", str(int(c.get("kills", 0))))
	_row("Died:", str(int(c.get("deaths", 0))))
	_gap()
	var q := Game.quest_text(c)
	_row("Quest:", q if q != "" else "None")
	_gap()
	char_box.add_child(UI.label("Stats", 15))
	for k in DB.STATS:
		_row("   " + String(STAT_EN.get(k, k)).left(3), "")
		var r := char_box.get_child(-1) as Control
		_show_stat(r, r.get_child(-1) as Label, c, k)
	_gap()
	_row("Total Exp.", str(int(c.get("total_xp", c["xp"]))))
	_row("Total Gold", Game.fmt(int(c["gold"]) + int(c["bank_gold"])))
	_row("Day", str(Game.day))


func _tab_guild(c: Dictionary) -> void:
	char_box.add_child(UI.label("Guilds", 15))
	var levels: Dictionary = c.get("guild_levels", {c["guild"]: c["level"]})
	for g in levels:
		var nm := String(DB.GUILDS[g]["name"]) if DB.GUILDS.has(g) else String(g)
		var lv := int(c["level"]) if g == c["guild"] else int(levels[g])
		_row("   %s (%d)" % [nm, lv], "")
	_gap()
	char_box.add_child(UI.label("Current Guild", 15))
	_row("   " + String(DB.GUILDS[c["guild"]]["name"]), "")
	_gap()
	char_box.add_child(UI.label("Guild Abilities", 15))
	for pair in [["Thieving", Game.THIEVING], ["Fighting", Game.FIGHTING], ["Perception", Game.PERCEPTION]]:
		var a := Game.ability(c, pair[1])
		_row("   " + String(pair[0]), "%d from %s" % [a[0], a[1]] if int(a[0]) > 0 else "-")
	_row("   Magical", str(Game.magic_skill(c)))


func _tab_look() -> void:
	var head := UI.hbox(4)
	char_box.add_child(head)
	for h in [["Name", 0], ["Guild", 96], ["Level", 44], ["Hits", 44]]:
		var l := UI.label(h[0], 14)
		if int(h[1]) == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size.x = h[1]
		head.add_child(l)
	for c in Game.party:
		var r := UI.hbox(4)
		char_box.add_child(r)
		var cells := [[String(c["name"]), 0], [String(DB.GUILDS[c["guild"]]["name"]), 96],
			[str(c["level"]), 44], [str(c["hp"]), 44]]
		for cell in cells:
			var l := UI.label(cell[0], 14)
			l.clip_text = true
			if int(cell[1]) == 0:
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			else:
				l.custom_minimum_size.x = cell[1]
			r.add_child(l)
	var others := Game.joinable()
	if not others.is_empty():
		_gap()
		char_box.add_child(UI.wrap_label(Lang.t("Også i byen: ") + ", ".join(others), 13, UI.DIM))


## The selected character's ten buffers (the original's lblBuffer). Right-click a spell or
## item to put it on a buffer; ✕ clears the buffer.
func _tab_buffers() -> void:
	var c := _cur()
	if not c.has("bag"):
		return
	for i in Game.BUFFER_COUNT:
		var r := UI.hbox(4)
		char_box.add_child(r)
		var txt := Game.buffer_text(c, i)
		var l := UI.label("%s. %s" % [str(i + 1) if i < 9 else "0", txt if txt != "" else "(Nothing)"], 14,
			UI.TEXT if txt != "" else UI.DIM)
		l.clip_text = true
		r.add_child(UI.expand(l))
		# ✕ is on all lines (invisible on empty ones), so the lines are the same height.
		var x := Button.new()
		x.text = "✕"
		x.focus_mode = Control.FOCUS_NONE
		x.tooltip_text = Lang.t("Tøm bufferen")
		x.disabled = txt == ""
		x.modulate.a = 1.0 if txt != "" else 0.0
		x.pressed.connect(func():
			Game.clear_buffer(c, i)
			Game.save_game()
			_changed())
		r.add_child(x)
	_gap()
	char_box.add_child(UI.wrap_label(Lang.t("Højreklik på en besværgelse eller ting for at lægge den på en buffer. Shift+1-0 bruger den.")
		, 13, UI.DIM))


## Submenu "Set Buffer": buffer 1-10 with what is there now. If one is picked, the
## spell/item is put there for the selected character.
func _buffer_submenu(kind: String, id: String) -> PopupMenu:
	var c := _cur()
	var sub := PopupMenu.new()
	sub.name = "buffers"
	for i in Game.BUFFER_COUNT:
		var txt := Game.buffer_text(c, i)
		sub.add_item("%s. %s" % [str(i + 1) if i < 9 else "0", txt if txt != "" else "(Nothing)"], i)
	sub.id_pressed.connect(func(n: int):
		Game.set_buffer(c, n, kind, id)
		Game.save_game()
		say_fn.call(Lang.t("%s ligger nu på buffer %d hos %s.") % [_buffer_name(kind, id), n + 1, c["name"]])
		_changed())
	return sub


func _buffer_name(kind: String, id: String) -> String:
	if kind == "spell" and DB.SPELLS.has(id):
		return String(DB.SPELLS[id]["name"])
	if DB.ITEMS.has(id):
		return Game.item_label(id)
	return id


## Can an item go on a buffer? Potions and items with a spell.
func _bufferable(id: String) -> bool:
	return DB.ITEMS.has(id) and (Game.is_drinkable(id) or Game.item_spell(id) != "")


## Right-click menu (or the Buffer button) for a spell: Cast, Info, Set Buffer ▸ and
## possibly Clear Buffer.
func _spell_menu(at: Vector2) -> void:
	var sid := _sel_spell()
	if sid == "":
		return
	var c := _cur()
	var pm := PopupMenu.new()
	pm.add_item("Cast", 0)
	pm.add_item("Info", 1)
	var bsub := _buffer_submenu("spell", sid)
	pm.add_child(bsub)
	pm.add_submenu_node_item("Set Buffer", bsub)
	var cur := Game.buffer_index(c, "spell", sid)
	if cur >= 0:
		pm.add_item(Lang.t("Fjern fra buffer %d") % (cur + 1), 2)
	pm.id_pressed.connect(func(id: int):
		if id == 0:
			_spell_cast()
		elif id == 1:
			_spell_info()
		elif id == 2:
			Game.clear_buffer(c, cur)
			Game.save_game()
			_changed())
	pm.popup_hide.connect(pm.queue_free, CONNECT_DEFERRED)
	spell_list.add_child(pm)
	pm.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


func _set_otab(t: String) -> void:
	otab = t
	_changed()


## When the Items list is rebuilt (for example after Equip), scrolling, highlight and focus are kept.
var _keep: Array = [-1.0, -1, ""]


func _capture_items() -> void:
	_keep = [-1.0, -1, ""]
	if item_list == null or not is_instance_valid(item_list) or not item_list.is_inside_tree():
		return
	_keep[0] = _pending_scroll if _pending_scroll >= 0.0 else item_list.get_v_scroll_bar().value
	var ks := item_list.get_selected_items()
	if not ks.is_empty():
		_keep[1] = ks[0]
	var fo := item_list.get_viewport().gui_get_focus_owner()
	if fo == item_list:
		_keep[2] = "list"
	elif fo is Button and fo.get_parent() != null and fo.get_parent().has_meta("item_buttons"):
		_keep[2] = String((fo as Button).get_meta("cmd", ""))


## What the Items list shows right now. If it is the same, the list is not rebuilt: otherwise it jumped
## up to the top (and an open menu closed) every time the screen was updated, for example every 4th second.
var _items_sig := ""


func _items_signature(c: Dictionary) -> String:
	# The icon choices (Options) must redraw the list too.
	var parts: Array = [String(c.get("name", "")), otab, str(Display.item_icons()), str(Display.own_pics)]
	for pc in Game.party:
		parts.append(String(pc.get("name", "")))
	for slot in DB.SLOTS:
		var id := String(c.get(slot, ""))
		parts.append(id)
		if id != "":
			parts.append(str(c.get("cursed", {}).get(slot, false)))
			parts.append(str(c.get("eqch", {}).get(slot, -1)))
			parts.append(str(Game.worn_id_level(c, slot)))
	var pack: Array = c["bag"]
	for k in pack.size():
		parts.append("%s|%d|%s" % [String(pack[k]), Game.id_level_at(c, k), Game.charge_suffix(c, k)])
	return "\n".join(parts)


func _refresh_objects(c: Dictionary) -> void:
	if otab == "items":
		var sig := _items_signature(c)
		if sig == _items_sig and item_list != null and is_instance_valid(item_list) and item_list.is_inside_tree():
			return
		_items_sig = sig
		_capture_items()
	else:
		_items_sig = ""
	UI.clear(obj_tabs)
	for t in [["items", "Items"], ["spells", "Spells"], ["comp", "Companions"]]:
		obj_tabs.add_child(UI.tab_button(t[1], otab == t[0], _set_otab.bind(t[0])))
	UI.clear(obj_box)
	match otab:
		"spells":
			_obj_spells(c)
		"comp":
			_obj_companions(c)
		_:
			_obj_items(c)


func _obj_items(c: Dictionary) -> void:
	var keep_scroll := _keep[0] as float
	var keep_sel := _keep[1] as int
	var keep_focus := _keep[2] as String
	_keep = [-1.0, -1, ""]
	var h := UI.hbox(6)
	obj_box.add_child(UI.expand(h))
	item_list = ItemList.new()
	item_list.fixed_icon_size = Vector2i(26, 26)
	h.add_child(UI.expand(item_list))
	item_rows = [{"kind": "hands"}]
	item_list.add_item(" 1  Hands")
	for slot in DB.SLOTS:
		var id := String(c.get(slot, ""))
		if id != "":
			item_rows.append({"kind": "slot", "slot": slot, "id": id})
			var cursed := " (cursed)" if c.get("cursed", {}).get(slot, false) else ""
			# What you wear is also shown by how well that exact copy is identified
			# (putting an item on does not identify it; the charges are only seen when it is known).
			var wl := Game.worn_id_level(c, slot)
			var wnm := String(DB.ITEMS[id]["name"]) if wl >= 3 else Game.label_for_level(id, wl)
			var chs := ""
			if Game.full_charges(id) > 0 and wl >= 3:
				chs = " [%d]" % int(c.get("eqch", {}).get(slot, Game.full_charges(id)))
			item_list.add_item("¤%2d  %s%s%s" % [item_rows.size(), wnm, chs, cursed],
				MordorPics.item_icon(id, wl < 2) if Display.item_icons() else null)
	var pack: Array = c["bag"]
	for k in pack.size():
		item_rows.append({"kind": "bag", "id": String(pack[k]), "k": k})
		var lv := Game.id_level_at(c, k)
		var nm := String(DB.ITEMS[pack[k]]["name"]) if lv >= 3 else Game.label_for_level(String(pack[k]), lv)
		item_list.add_item(" %2d  %s%s" % [item_rows.size(), nm, Game.charge_suffix(c, k)],
			MordorPics.item_icon(String(pack[k]), lv < 2) if Display.item_icons() else null)
	# Double-click: something worn is taken off; something in the bag is used (like Use).
	item_list.item_activated.connect(func(i: int):
		if i < item_rows.size() and String(item_rows[i]["kind"]) == "slot":
			_item_equip()
		else:
			_item_use())
	# Drag an item from the bag: drop it on another character's name (give) or on the store (sell).
	item_list.set_drag_forwarding(_drag_item, Callable(), Callable())
	item_list.item_selected.connect(func(i: int):
		if select_fn.is_valid() and i < item_rows.size() and item_rows[i].has("k"):
			select_fn.call(int(item_rows[i]["k"])))
	# Right-click: a menu with Equip, Use, Drop and Info (the buttons are still there).
	item_list.allow_rmb_select = true
	item_list.item_clicked.connect(func(idx: int, at: Vector2, button: int):
		if button != MOUSE_BUTTON_RIGHT:
			return
		item_list.select(idx)
		var pm := PopupMenu.new()
		for k in ["Equip", "Use", "Drop", "Info"]:
			pm.add_item(k)
		pm.id_pressed.connect(func(id: int): [_item_equip, _item_use, _item_drop, _item_info][id].call())
		# Give to ▸ the others in the party (only items in the bag).
		var others: Array = Game.party.filter(func(pc): return pc != _cur())
		if idx < item_rows.size() and String(item_rows[idx]["kind"]) == "bag" and not others.is_empty():
			var sub := PopupMenu.new()
			sub.name = "give"
			for pc in others:
				sub.add_item(String(pc["name"]))
			var k := int(item_rows[idx]["k"])
			sub.id_pressed.connect(func(j: int):
				var msg := ItemDrag.give(ItemDrag.payload(_cur(), k), others[j], give_check)
				say_fn.call(msg)
				_changed())
			pm.add_child(sub)
			pm.add_submenu_node_item("Give to", sub)
		# Set Buffer ▸ 1-10 for potions and items with a spell.
		if idx < item_rows.size() and String(item_rows[idx]["kind"]) in ["bag", "slot"] \
				and _bufferable(String(item_rows[idx]["id"])):
			var bsub := _buffer_submenu("item", String(item_rows[idx]["id"]))
			pm.add_child(bsub)
			pm.add_submenu_node_item("Set Buffer", bsub)
		pm.popup_hide.connect(pm.queue_free, CONNECT_DEFERRED)
		item_list.add_child(pm)
		pm.popup(Rect2i(Vector2i(item_list.get_screen_position() + at), Vector2i.ZERO)))
	var col := UI.vbox(4)
	col.alignment = BoxContainer.ALIGNMENT_END
	col.set_meta("item_buttons", true)
	h.add_child(col)
	var focus_btn: Button = null
	for b in [["Equip", _item_equip], ["Use", _item_use], ["Drop", _item_drop], ["Info", _item_info]]:
		var bt := UI.button(b[0], b[1], 70)
		bt.set_meta("cmd", b[0])
		col.add_child(bt)
		if keep_focus == b[0]:
			focus_btn = bt
	# Give to: the same choice of party member as in the right-click menu.
	var gbt := Button.new()
	gbt.text = "Give to"
	gbt.focus_mode = Control.FOCUS_NONE
	gbt.custom_minimum_size.x = 70
	gbt.pressed.connect(func(): _item_give(gbt))
	gbt.set_meta("cmd", "Give to")
	col.add_child(gbt)
	if keep_focus == "Give to":
		focus_btn = gbt
	if keep_sel >= 0 and item_list.item_count > 0:
		item_list.select(mini(keep_sel, item_list.item_count - 1))
	if keep_scroll > 0.0:
		_restore_scroll.call_deferred(item_list, keep_scroll)
	if keep_focus == "list":
		item_list.grab_focus.call_deferred()
	elif focus_btn != null:
		focus_btn.grab_focus.call_deferred()


func _drag_item(at: Vector2) -> Variant:
	if item_list == null:
		return null
	var i := item_list.get_item_at_position(at, true)
	if i < 0 or i >= item_rows.size():
		return null
	var kind := String(item_rows[i]["kind"])
	if kind != "bag" and kind != "slot":
		return null
	var c := _cur()
	var k := int(item_rows[i].get("k", -1))
	var prev := UI.hbox(6)
	var ic := TextureRect.new()
	ic.texture = item_list.get_item_icon(i)
	ic.custom_minimum_size = Vector2(26, 26)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev.add_child(ic)
	prev.add_child(UI.label(item_list.get_item_text(i).strip_edges(), 15, UI.GOLD))
	prev.modulate.a = 0.85
	item_list.set_drag_preview(prev)
	# Something worn can be dragged to Uncurse in the store.
	if kind == "slot":
		return ItemDrag.slot_payload(c, String(item_rows[i]["slot"]))
	return ItemDrag.payload(c, k)


## Scrolling waiting to be set (the list may be rebuilt again before it happens).
var _pending_scroll := -1.0


func _restore_scroll(l: ItemList, v: float) -> void:
	if not is_instance_valid(l):
		return
	_pending_scroll = v
	# Wait one more frame, so the list has got its height before scrolling.
	await l.get_tree().process_frame
	if is_instance_valid(l) and l == item_list:
		l.get_v_scroll_bar().value = v
		_pending_scroll = -1.0


func _sel_item() -> Dictionary:
	if not is_instance_valid(item_list):   # the bag is not shown (Spells or Companions is)
		return {}
	var sel := item_list.get_selected_items()
	if sel.is_empty() or sel[0] >= item_rows.size():
		return {}
	return item_rows[sel[0]]


## A paralyzed character cannot touch their items: Equip, Use and Drop do nothing (cmdCommand_Click,
## FRMCHAR3.BAS:203: "If Ailments(2) = False"; OpenDejenol OnSheetEquip/OnSheetUse/OnSheetDrop).
## An item on a hotkey (buffer) does not have that check and can still be used.
func _held_fast(c: Dictionary) -> bool:
	if not Game.is_paralyzed(c):
		return false
	say_fn.call(Lang.t("%s er lammet og kan ikke røre sine ting.") % c["name"])
	return true


func _item_equip() -> void:
	var r := _sel_item()
	var c := _cur()
	if r.is_empty() or String(r["kind"]) == "hands":
		return
	if _held_fast(c):
		return
	if String(r["kind"]) == "slot":
		say_fn.call(Game.unequip_slot(c, String(r["slot"])))
	else:
		# The exact copy selected (before, the first of the same kind was put on).
		say_fn.call(Game.equip_item(c, String(r["id"]), int(r.get("k", -1))))
	Game.save_game()
	_changed()


func _item_use() -> void:
	var r := _sel_item()
	var c := _cur()
	if r.is_empty() or String(r["kind"]) == "hands":
		return
	if _held_fast(c):
		return
	var id := String(r["id"])
	var it: Dictionary = DB.ITEMS[id]
	var slot := String(r.get("slot", "")) if String(r["kind"]) == "slot" else ""
	# The slot in the bag: it is the selected copy's charges that are counted and used.
	var k := int(r.get("k", -1)) if slot == "" else -1
	if Game.item_spell(id) != "" or (int(it.get("special", 0)) > 0 and it["type"] != "stat") or slot != "":
		var prob := Game.item_use_problem(c, id, slot, k)
		if prob != "":
			say_fn.call(prob)
		elif Game.item_spell(id) == "":
			say_fn.call(Game.use_special(c, id, slot, k))
		elif use_fn.is_valid():
			use_fn.call({"m": Game.active, "kind": "item", "id": id, "slot": slot, "k": k})
		else:
			say_fn.call("Must be in Dungeon to Use items.")
		Game.save_game()
		_changed()
		return
	if it["type"] == "stat":
		say_fn.call(Game.use_stat_item(c, id))
	elif Game.is_drinkable(id):
		if use_fn.is_valid():
			use_fn.call({"m": Game.active, "kind": "potion", "id": id})
		else:
			say_fn.call("Must be in Dungeon to Use items.")
	elif Game.item_slot(id) != "":
		say_fn.call(Game.equip_item(c, id, k))
	else:
		say_fn.call("%s, the Item doesn't appear to do much of anything." % c["name"])
	Game.save_game()
	_changed()


func _item_drop() -> void:
	var r := _sel_item()
	if r.is_empty() or String(r["kind"]) != "bag":
		return
	if _held_fast(_cur()):
		return
	var pack: Array = _cur()["bag"]
	var i := int(r.get("k", pack.find(String(r["id"]))))
	if i < 0 or i >= pack.size():
		return
	# Confirm first: an item you drop is gone for ever (it cannot be picked up again).
	var label := Game.label_for_level(String(pack[i]), Game.id_level_at(_cur(), i))
	var dlg := ConfirmationDialog.new()
	dlg.title = "DROP ITEM"
	dlg.dialog_text = "Drop %s?\nIt will be gone for good." % label
	dlg.ok_button_text = "Drop"
	dlg.cancel_button_text = "Cancel"
	dlg.process_mode = Node.PROCESS_MODE_ALWAYS
	var host: Node = item_list if item_list != null and item_list.is_inside_tree() else self
	host.add_child(dlg)
	var who := _cur()
	var id := String(pack[i])
	dlg.confirmed.connect(func():
		dlg.queue_free()
		_do_drop(who, i, id))
	dlg.canceled.connect(dlg.queue_free)
	UI.popup_dialog(dlg)


func _do_drop(c: Dictionary, i: int, id: String) -> void:
	var pack: Array = c["bag"]
	var r := {"id": id}
	if i >= 0 and i < pack.size() and String(pack[i]) == id:
		Game.remove_item_at(c, i)
		say_fn.call(Lang.t("%s smider %s væk.") % [c["name"], Game.item_label(String(r["id"]))])
	Game.save_game()
	_changed()


## The Give to button: pick another party member in a small menu by the button.
func _item_give(bt: Control) -> void:
	var sel := item_list.get_selected_items()
	if sel.is_empty() or sel[0] >= item_rows.size():
		say_fn.call(Lang.t("Vælg først en ting i tasken."))
		return
	var row: Dictionary = item_rows[sel[0]]
	if String(row["kind"]) != "bag":
		say_fn.call(Lang.t("Tag tingen af før du giver den væk."))
		return
	var others: Array = Game.party.filter(func(pc): return pc != _cur())
	if others.is_empty():
		say_fn.call(Lang.t("Der er ingen andre i gruppen."))
		return
	var k := int(row["k"])
	var pm := PopupMenu.new()
	pm.name = "give_btn"
	pm.process_mode = Node.PROCESS_MODE_ALWAYS
	for pc in others:
		pm.add_item(String(pc["name"]))
	pm.id_pressed.connect(func(j: int):
		var msg := ItemDrag.give(ItemDrag.payload(_cur(), k), others[j], give_check)
		say_fn.call(msg)
		_changed())
	pm.popup_hide.connect(pm.queue_free, CONNECT_DEFERRED)
	item_list.add_child(pm)
	pm.popup(Rect2i(Vector2i(bt.get_screen_position() + Vector2(0, bt.size.y)), Vector2i.ZERO))


func _item_info() -> void:
	var r := _sel_item()
	if r.is_empty() or String(r["kind"]) == "hands":
		return
	if r.has("k"):
		var lv := Game.id_level_at(_cur(), int(r["k"]))
		show_item(String(r["id"]), lv >= 3, lv)
	else:
		# Worn equipment: by how well that exact copy is identified.
		var wl := Game.worn_id_level(_cur(), String(r.get("slot", "")))
		show_item(String(r["id"]), wl >= 3, wl)


## Show an item under Misc as in the original's Info window.
var info_known := true


var info_idl := -1


func show_item(id: String, known: bool = true, idl: int = -1) -> void:
	info_item = id
	info_known = known
	info_idl = idl
	tab = "misc"
	_changed()


func _tab_item(id: String) -> void:
	var it: Dictionary = DB.ITEMS[id]
	if not info_known:
		var idl := info_idl if info_idl >= 0 else Game.id_level(id)
		_row("Item", Game.item_label(id))
		if idl >= 2 and it.has("raw_atk"):
			_row("Att/Def", "%d/%d" % [int(it["raw_atk"]), int(it["raw_def"])])
		_gap()
		_row("ID Lev:", "")
		char_box.add_child(UI.label(Game.ID_LEVEL_NAMES[idl], 15))
		return
	_row("Item", String(it["name"]))
	if it.has("raw_atk"):
		var ad := "%d/%d" % [int(it["raw_atk"]), int(it["raw_def"])]
		if String(it.get("type", "")) == "weapon":
			ad += " [%s]" % str(snappedf(float(it.get("mult", 1.0)), 0.1))
		_row("Att/Def", ad)
	elif String(it.get("type", "")) == "weapon":
		var d: Array = it["dice"]
		_row("Att/Def", "%dd%d / %d" % [d[0], d[1], int(it.get("ac", 0))])
	elif it.has("ac"):
		_row("Att/Def", "0/%d" % int(it["ac"]))
	var restricted := Game.guild_names(id) != Lang.t("alle")
	_row("Class", "%s%s" % [String(it.get("kind", it.get("type", ""))),
		" (Class Restricted)" if restricted else " (Not Class Restricted)"])
	_item_extra(id, it)
	_gap()
	# Requirements and changes to the stats.
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 14)
	char_box.add_child(grid)
	grid.add_child(UI.label("", 15))
	for h in ["Str", "Int", "Wis", "Con", "Cha", "Dex"]:
		grid.add_child(UI.label(h, 15))
	var req: Dictionary = it.get("req", {})
	var mods: Dictionary = it.get("mods", {})
	for pair in [["Req", req], ["Mod", mods]]:
		grid.add_child(UI.label(pair[0], 15))
		for st in DB.STATS:
			var v := int(pair[1].get(st, 0))
			var l := UI.label(("%+d" % v) if pair[0] == "Mod" and v != 0 else str(v), 15)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			grid.add_child(l)
	_gap()
	var cols := UI.hbox(20)
	char_box.add_child(cols)
	var lft := UI.vbox(2)
	cols.add_child(lft)
	# Like the original's Misc page (ItemInfoPage): what the item does, hands and swings,
	# which spell it casts, and which stats and resistances it gives.
	var special := int(it.get("special", 0))
	var sp_text := ""
	if special >= 1 and special <= 10:
		sp_text = "Modifies Stat(s)"
	elif special == 11:
		sp_text = "Adds 50 Spell Points"
	elif special == 12:
		sp_text = "Adds 200 Spell Points"
	elif special == 13 or special == 14:
		sp_text = "Subtracts Age"
	if sp_text != "":
		lft.add_child(UI.label(sp_text, 15))
	var hands := int(it.get("hands", 1 if String(it.get("type", "")) == "weapon" else 0))
	if hands > 0:
		var words := ["Zero", "One", "Two", "Three", "Four"]
		var hl := "%s-handed Item" % words[clampi(hands, 0, 4)]
		var sw := int(it.get("swings", 0))
		if sw == 1:
			hl += ", 1 swing"
		elif sw > 1:
			hl += ", %d swings" % sw
		lft.add_child(UI.label(hl, 15))
	else:
		lft.add_child(UI.label("Requires no hands", 15))
	var sid := Game.item_spell(id)
	if sid != "" and DB.SPELLS.has(sid):
		lft.add_child(UI.label("Casts \"%s\"" % DB.SPELLS[sid]["name"], 15, UI.MANA))
		var sl := int(it.get("spelllvl", 0))
		lft.add_child(UI.label("at a Spell Level of %d" % sl if sl > 0 else "at the casters Spell Level", 15))
		if Game.full_charges(id) > 0:
			lft.add_child(UI.label("%d charges" % Game.full_charges(id), 15))
	var gifts := []
	var ab := int(it.get("iabil", 0))
	for k in 6:
		if ab & (1 << k):
			gifts.append(["Levitate", "Invisible", "Protect", "See Invisible", "Critical Hit", "Backstab"][k])
	var rf := int(it.get("resfl", 0))
	for k in RESIST_NAMES.size():
		if rf & (1 << k):
			gifts.append("%s Res" % resist_name(k))
	for g in gifts:
		var gl := UI.label("  " + String(g), 15, UI.GOOD)
		lft.add_child(gl)
	var rgt := UI.vbox(2)
	cols.add_child(rgt)
	rgt.add_child(UI.label("Allowed Guilds", 15))
	var grid2 := GridContainer.new()
	grid2.columns = 2
	grid2.add_theme_constant_override("h_separation", 28)
	grid2.add_theme_constant_override("v_separation", 0)
	rgt.add_child(grid2)
	for pair in Game.item_guild_levels(id):
		grid2.add_child(UI.label(String(pair[0]), 15))
		var lv := UI.label(str(pair[1]), 15)
		lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid2.add_child(lv)
	_gap()
	_row("ID Lev:", "")
	char_box.add_child(UI.label("Completely Identified", 15))


## Extra lines in Info: damage, price, how deep it is found, and a comparison with
## what the character wears in the same slot (green = better, red = worse).
func _item_extra(id: String, it: Dictionary) -> void:
	var weapon := String(it.get("type", "")) == "weapon"
	if weapon:
		_row("Damage Modifier", "x%s" % str(snappedf(float(it.get("mult", 1.0)), 0.1)))
	_row("List Price", Game.fmt(int(it.get("price", 0))))
	_row("Sell Value", Game.fmt(Game.store_sell_price(id, 3, -1)))
	_row("Found from Dungeon Level", str(int(it.get("level", 0))))
	var slot := Game.item_slot(id)
	var c := _cur()
	if slot == "" or c.is_empty():
		return
	var worn := String(c.get(slot, ""))
	if worn == id:
		return
	_gap()
	if worn == "" or not DB.ITEMS.has(worn):
		_row("Compared to", "(nothing equipped)", UI.DIM)
		return
	var w: Dictionary = DB.ITEMS[worn]
	_row("Compared to", String(w["name"]), UI.DIM)
	var da := int(it.get("raw_atk", 0)) - int(w.get("raw_atk", 0))
	var dd := int(it.get("raw_def", 0)) - int(w.get("raw_def", 0))
	_row("Att/Def change", "%+d / %+d" % [da, dd], _cmp_col(da + dd))
	if weapon and String(w.get("type", "")) == "weapon":
		var m1 := float(it.get("mult", 1.0))
		var m0 := float(w.get("mult", 1.0))
		var pct := roundi((m1 / maxf(0.1, m0) - 1.0) * 100.0)
		_row("Damage change", "x%s vs x%s (%+d%%)" % [str(snappedf(m1, 0.1)), str(snappedf(m0, 0.1)), pct], _cmp_col(pct))


func _cmp_col(v: int) -> Color:
	if v > 0:
		return UI.GOOD
	if v < 0:
		return UI.BAD
	return UI.TEXT


func _obj_spells(c: Dictionary) -> void:
	var top := UI.hbox(6)
	obj_box.add_child(top)
	top.add_child(UI.label("Spell Type", 14))
	var all := Game.spells_for(c)
	var classes := []
	for sid in all:
		var mc := int(DB.SPELLS[sid].get("mclass", -1))
		if mc >= 0 and not classes.has(mc):
			classes.append(mc)
	classes.sort()
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.add_item("All")
	for mc in classes:
		opt.add_item(school_name(mc) if mc < SPELL_CLASSES.size() else str(mc))
		if mc == spell_class:
			opt.select(opt.item_count - 1)
	opt.item_selected.connect(func(i: int):
		spell_class = -1 if i == 0 else int(classes[i - 1])
		_changed())
	top.add_child(UI.expand(opt))
	spell_list = ItemList.new()
	spell_list.fixed_icon_size = Vector2i(26, 26)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.INFO_BG
	sb.border_color = UI.SHADOW
	sb.set_border_width_all(2)
	sb.set_content_margin_all(3)
	spell_list.add_theme_stylebox_override("panel", sb)
	obj_box.add_child(UI.expand(spell_list))
	spell_rows = []
	for sid in all:
		var sp: Dictionary = DB.SPELLS[sid]
		if spell_class >= 0 and int(sp.get("mclass", -1)) != spell_class:
			continue
		spell_rows.append(sid)
		var bi := Game.buffer_index(c, "spell", sid)
		var tag := ("[%s] " % (str(bi + 1) if bi < 9 else "0")) if bi >= 0 else ""
		spell_list.add_item("%s%s   (Lev %d, %d points)" % [tag, sp["name"], int(sp.get("level", 1)), Game.spell_cost(c, sp)],
			MordorPics.spell_icon(String(sid)) if Display.modern else null)
	if spell_rows.is_empty():
		spell_list.add_item(Lang.t("(ingen besværgelser)"))
		spell_list.set_item_disabled(0, true)
	# Right-click: Cast, Info and Set Buffer ▸ 1-10 (the original drags to a buffer).
	spell_list.allow_rmb_select = true
	spell_list.item_clicked.connect(func(idx: int, at: Vector2, button: int):
		if button != MOUSE_BUTTON_RIGHT or idx >= spell_rows.size():
			return
		spell_list.select(idx)
		_spell_menu(spell_list.get_screen_position() + at))
	var bot := UI.hbox(6)
	bot.alignment = BoxContainer.ALIGNMENT_END
	obj_box.add_child(bot)
	bot.add_child(UI.button("Cast", _spell_cast, 70))
	bot.add_child(UI.button("Info", _spell_info, 70))
	# The same menu without right-click (phone and controller).
	var bbt := Button.new()
	bbt.text = "Buffer"
	bbt.focus_mode = Control.FOCUS_NONE
	bbt.custom_minimum_size.x = 70
	bbt.pressed.connect(func(): _spell_menu(bbt.get_screen_position() + Vector2(0, bbt.size.y)))
	bot.add_child(bbt)


func _sel_spell() -> String:
	var sel := spell_list.get_selected_items()
	if sel.is_empty() or sel[0] >= spell_rows.size():
		return ""
	return String(spell_rows[sel[0]])


func _spell_cast() -> void:
	var sid := _sel_spell()
	if sid == "":
		return
	var entry := {"m": Game.active, "kind": "spell", "id": sid}
	if use_fn.is_valid():
		use_fn.call(entry)
	else:
		var t := Game.cast_outside(entry)
		if Game.pending_warp:
			Game.finish_warp(t)
			return
		if t != "":
			say_fn.call(t)
	_changed()


## quiet: only the character window is redrawn (the controller sheet shows info while the list keeps the highlight).
func _spell_info(quiet := false) -> void:
	var sid := _sel_spell()
	if sid == "":
		return
	var sp: Dictionary = DB.SPELLS[sid]
	var mc := int(sp.get("mclass", -1))
	var kind := String(sp.get("type", ""))
	info_item = ""
	info_text = "Spell: \"%s\"\nClass: %s\nPoints: %d\nLevel: %d\n\n%s" % [sp["name"],
		school_name(mc), Game.spell_cost(_cur(), sp),
		int(sp.get("level", 1)),
		"COMBAT Spell." if kind in ["dmg_one", "dmg_all", "banish"] else "NON-COMBAT Spell."]
	tab = "misc"
	if quiet:
		refresh_char()
		return
	_changed()


func _obj_companions(c: Dictionary) -> void:
	var comps: Array = c.get("companions", [])
	if comps.is_empty():
		var l := UI.label("No Companions", 15)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		obj_box.add_child(l)
		return
	for i in comps.size():
		var m: Dictionary = comps[i]
		var r := UI.row("%d. %s" % [i + 1, Game.comp_name(m)], "%d/%d" % [m["hp"], m["max_hp"]])
		# Click on a companion: show an info window.
		r.mouse_filter = Control.MOUSE_FILTER_STOP
		r.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		r.tooltip_text = "Click for info"
		r.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				show_companion(c, m))
		obj_box.add_child(r)
	var hint := UI.label("Click a companion for info.", 12, UI.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_box.add_child(hint)


var comp_win: Control


## What is known about a companion: [[label, value, is it bad news?], ...]. How much is shown
## follows how well it is identified. Also used by the controller sheet (PadSheet).
func companion_facts(m: Dictionary) -> Array:
	var idl := int(m.get("idl", 0))
	var dead := _comp_dead(m)
	var out := [["Name", Game.comp_name(m), false], ["Level", str(int(m.get("glvl", 1))), false],
		["Hits", "Dead" if dead else "%d/%d" % [int(m["hp"]), int(m["max_hp"])], dead]]
	if idl <= 1:
		out.append(["Att/Def", "%d/%d" % [int(m.get("matk", 0)), int(m.get("mdef", 0))], false])
	if idl == 0:
		out.append(["Alignment", ["Good", "Neutral", "Evil"][clampi(int(m.get("align", 1)), 0, 2)], false])
	out.append(["Size", Game.lib_size(m), false])
	out.append(["Binding", "Free Will" if int(m.get("binding", 0)) == Game.FREE_WILL else Game.bind_describe(m), false])
	if idl > 0:
		out.append(["ID Lev:", Game.ID_LEVEL_NAMES[clampi(3 - idl, 0, 3)], false])
	return out


## Info window for a companion: picture, numbers, binding and the library's knowledge.
func show_companion(c: Dictionary, m: Dictionary) -> void:
	_close_companion()
	var host: Node = obj_win.get_tree().current_scene if obj_win.get_tree().current_scene is Control else obj_win.get_tree().root
	var over := Control.new()
	over.name = "CompanionInfo"
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_close_companion())
	over.add_child(dim)
	var pair := UI.centered_window(Game.comp_name(m))
	var cc: Control = pair[0]
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(cc)
	var w: PanelContainer = pair[1]
	w.custom_minimum_size = Vector2(560, 0)
	var body := UI.vbox(8)
	UI.window_body(w).add_child(body)
	var top := UI.hbox(12)
	body.add_child(top)
	var tex := MordorPics.monster_texture(m)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(150, 150)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		top.add_child(tr)
	var rows := UI.vbox(2)
	rows.custom_minimum_size.x = 260
	top.add_child(UI.expand(rows))
	for f in companion_facts(m):
		rows.add_child(UI.row(f[0], f[1], 14, Color(1, 0.4, 0.4) if f[2] else UI.TEXT))
	# The library's page (stats and resistance are shown as you get to know the creature).
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(540, 190)
	body.add_child(scroll)
	var txt := UI.wrap_label(Game.lib_monster_text(m), 13)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(txt)
	var btns := UI.hbox(8)
	btns.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(btns)
	var warn := UI.wrap_label(RELEASE_WARNING, 13)
	warn.add_theme_color_override("font_color", Color("#a00000"))
	warn.visible = false
	body.add_child(warn)
	body.move_child(warn, btns.get_index())
	if can_attack(c, m):
		var att := Button.new()
		att.text = "Attack"
		att.focus_mode = Control.FOCUS_NONE
		att.pressed.connect(func():
			if att.text == "Attack":
				att.text = "Really attack?"
				return
			_close_companion()
			let_go(c, m, true))
		btns.add_child(att)
	var rel := Button.new()
	rel.text = "Release"
	rel.focus_mode = Control.FOCUS_NONE
	rel.pressed.connect(func():
		if rel.text == "Release":
			rel.text = "Really release?"
			warn.visible = release_risky(m)
			return
		_close_companion()
		let_go(c, m, false))
	btns.add_child(rel)
	btns.add_child(UI.button("Close", _close_companion, 90))
	host.add_child(over)
	comp_win = over
	# Esc closes the window.
	over.focus_mode = Control.FOCUS_ALL
	over.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			over.accept_event()
			_close_companion())
	over.grab_focus()


const RELEASE_WARNING := "WARNING: The companion is bound, so it may turn on you!"


func _comp_dead(m: Dictionary) -> bool:
	return not bool(m.get("alive", true)) or m.has("fell") or int(m["hp"]) <= 0


func can_attack(c: Dictionary, m: Dictionary) -> bool:
	return let_go_fn.is_valid() and bool(c.get("alive", true)) and not _comp_dead(m)


## Only a bound companion may turn on its owner when it is released, and only in the dungeon.
func release_risky(m: Dictionary) -> bool:
	return let_go_fn.is_valid() and not _comp_dead(m) and int(m.get("binding", 0)) > 0


## Release or attack a companion (also used by PadSheet).
func let_go(c: Dictionary, m: Dictionary, attack: bool) -> void:
	if let_go_fn.is_valid():
		let_go_fn.call(c, m, attack)
	else:
		c["companions"].erase(m)
		if say_fn.is_valid():
			say_fn.call("%s leaves the party." % Game.comp_name(m))
		# Save right away, so the companion is not back if the game is closed right after.
		Game.save_game()
	_changed()


func _close_companion() -> void:
	if is_instance_valid(comp_win):
		comp_win.queue_free()
	comp_win = null


func _cur() -> Dictionary:
	return Game.active_char()

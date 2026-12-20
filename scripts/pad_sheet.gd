class_name PadSheet
extends Control
## Karakterark og taske i controller-layoutet (dybet og byen). Faner med LB/RB, anden karakter
## med LT/RT, B lukker. Indholdet er de samme Sheets som i det almindelige layout, bare lagt i
## et nyt skelet: portrætkort til venstre, listen i midten og detaljerne til højre.

const TABS := [["items", "Bag"], ["spells", "Spells"], ["stats", "Stats"], ["buffers", "Buffers"],
	["resist", "Resist."], ["guild", "Guild"], ["char", "Char"], ["look", "Look"], ["comp", "Companions"]]
const OBJ_TABS := ["items", "spells", "comp"]

var sheets: Sheets
var cur := "items"
var tab_row: HBoxContainer
var who_box: HBoxContainer
var left: PanelContainer
var mid: PanelContainer
var right: PanelContainer
var prompts: HBoxContainer
var _cbody: Control
var _obody: Control
var _hooked_items: ItemList
var _hooked_spells: ItemList


func setup(s: Sheets) -> void:
	sheets = s
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.015, 0.01, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 40)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)
	var v := UI.vbox(10)
	margin.add_child(v)
	# Øverst: fanerne (LB/RB) og hvem arket viser (LT/RT).
	var top := UI.hbox(12)
	v.add_child(top)
	var tchip := PadHud.chip()
	top.add_child(tchip)
	tab_row = UI.hbox(6)
	tchip.add_child(tab_row)
	top.add_child(UI.expand(Control.new()))
	var wchip := PadHud.chip()
	top.add_child(wchip)
	who_box = UI.hbox(8)
	wchip.add_child(who_box)
	# Midten: portrætkort, liste og detaljer.
	var body := UI.hbox(12)
	v.add_child(UI.expand(body))
	left = PanelContainer.new()
	var tb := PadHud.box("frame_card", 26, [16, 16, 16, 16])
	if tb != null:
		left.add_theme_stylebox_override("panel", tb)
	left.custom_minimum_size.x = 250
	body.add_child(left)
	mid = UI.window("")
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_stretch_ratio = 1.3
	body.add_child(mid)
	right = UI.window("")
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	# De to Sheets-vinduers indhold flyttes herind; deres egne fanerækker skjules.
	_cbody = UI.window_body(sheets.char_win).get_child(0)
	_obody = UI.window_body(sheets.obj_win).get_child(0)
	sheets.tab_rows.visible = false
	sheets.obj_tabs.visible = false
	# Nederst: knapperne.
	var pchip := PadHud.chip()
	pchip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pchip)
	prompts = UI.hbox(18)
	pchip.add_child(prompts)
	visible = false


func open() -> void:
	visible = true
	_show_tab()
	focus_first()


func close() -> void:
	visible = false
	var fo := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if fo != null:
		fo.release_focus()


func focus_first() -> void:
	var f := first_focus()
	if f != null:
		f.grab_focus()


func first_focus() -> Control:
	var lst: Control = sheets.item_list if cur == "items" else (sheets.spell_list if cur == "spells" else null)
	if lst != null and is_instance_valid(lst) and lst.is_visible_in_tree():
		if lst is ItemList and (lst as ItemList).item_count > 0 and (lst as ItemList).get_selected_items().is_empty():
			(lst as ItemList).select(0)
			(lst as ItemList).item_selected.emit(0)
		return lst
	var f := Pad.first_focusable(mid)
	return f if f != null else Pad.first_focusable(right)


## Efter en handling (fx en eliksir): kun kortet og navnet; listerne beholder markeringen.
func update() -> void:
	if visible:
		_fill_who()
		_fill_left()


## Efter LT/RT: tegn det hele om.
func refresh() -> void:
	if not visible:
		return
	_show_tab()


func step_tab(d: int) -> void:
	var i := 0
	for k in TABS.size():
		if TABS[k][0] == cur:
			i = k
	cur = String(TABS[posmod(i + d, TABS.size())][0])
	_show_tab()
	focus_first()


func _show_tab() -> void:
	var obj := cur in OBJ_TABS
	if obj:
		sheets.otab = cur
		if sheets.tab != "misc":
			sheets.tab = "misc"
			sheets.info_text = ""
			sheets.info_item = ""
	else:
		sheets.tab = cur
	sheets.refresh()
	_put(_obody if obj else _cbody, mid)
	if obj:
		_put(_cbody, right)
	right.visible = obj
	UI.set_window_title(mid, _tab_name(cur))
	UI.set_window_title(right, Lang.t("Detaljer") if obj else "")
	Pad.enable_focus(mid)
	Pad.enable_focus(right)
	_hook_lists()
	_fill_tabs()
	_fill_who()
	_fill_left()
	_fill_prompts()


func _put(node: Control, win: PanelContainer) -> void:
	var dest := UI.window_body(win)
	if node.get_parent() == dest:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	dest.add_child(node)


func _tab_name(t: String) -> String:
	for e in TABS:
		if e[0] == t:
			return String(e[1])
	return t


## Markeres en ting eller besværgelse, vises den med det samme til højre (som Info).
func _hook_lists() -> void:
	var il := sheets.item_list
	if il != null and is_instance_valid(il) and il != _hooked_items:
		_hooked_items = il
		il.item_selected.connect(func(_i: int):
			if visible and cur == "items":
				sheets.call("_item_info"))
	var sl := sheets.spell_list
	if sl != null and is_instance_valid(sl) and sl != _hooked_spells:
		_hooked_spells = sl
		sl.item_selected.connect(func(_i: int):
			if visible and cur == "spells":
				sheets.call("_spell_info", true))
		sl.item_activated.connect(func(_i: int):
			if visible and cur == "spells":
				sheets.call("_spell_cast"))


func _fill_tabs() -> void:
	UI.clear(tab_row)
	tab_row.add_child(PadHud.glyph("LB", 14))
	for e in TABS:
		var on := String(e[0]) == cur
		var l := UI.label(String(e[1]), 16 if on else 14, UI.SKIN_TITLE if on else PadHud.DIM)
		if on:
			l.add_theme_color_override("font_outline_color", Color(0.4, 0.25, 0.05))
			l.add_theme_constant_override("outline_size", 3)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tab_row.add_child(l)
	tab_row.add_child(PadHud.glyph("RB", 14))


func _fill_who() -> void:
	UI.clear(who_box)
	if Game.party.size() > 1:
		who_box.add_child(PadHud.glyph("LT", 14))
	var n := UI.label(String(Game.active_char().get("name", "")), 17, UI.SKIN_TITLE)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who_box.add_child(n)
	if Game.party.size() > 1:
		var k := UI.label("%d/%d" % [Game.active + 1, Game.party.size()], 13, PadHud.DIM)
		k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		who_box.add_child(k)
		who_box.add_child(PadHud.glyph("RT", 14))


func _fill_left() -> void:
	UI.clear(left)
	var c := Game.active_char()
	if not c.has("name"):
		return
	var v := UI.vbox(6)
	left.add_child(v)
	var pic := TextureRect.new()
	pic.texture = MordorPics.portrait(MordorPics.portrait_of(c))
	pic.custom_minimum_size = Vector2(150, 150)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not c["alive"]:
		pic.modulate = Color(0.4, 0.4, 0.4)
	v.add_child(pic)
	var nm := UI.label(String(c["name"]), 20, UI.SKIN_TITLE)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	v.add_child(nm)
	var sub := UI.label("%s %s %d" % [DB.RACES[c["race"]]["name"], DB.GUILDS[c["guild"]]["name"], int(c["level"])],
		14, PadHud.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var st := Game.status_text(c)
	if st != "OK":
		var sl := UI.label(st, 14, Color(1.0, 0.5, 0.4))
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(sl)
	v.add_child(_stat_line("HP", "%d / %d" % [int(c["hp"]), int(c["max_hp"])]))
	v.add_child(PadHud.bar(float(c["hp"]) / maxf(1.0, float(c["max_hp"])), Color(0.78, 0.25, 0.17)))
	var mmax := Game.max_mp_total(c)
	if mmax > 0:
		v.add_child(_stat_line("MP", "%d / %d" % [int(c["mp"]), mmax]))
		v.add_child(PadHud.bar(float(c["mp"]) / float(mmax), Color(0.24, 0.48, 0.84)))
	v.add_child(_stat_line("Gold", str(int(c.get("gold", 0)))))
	var pack: Array = c.get("bag", [])
	v.add_child(_stat_line("Bag", "%d" % pack.size()))


func _stat_line(a: String, b: String) -> Control:
	var h := UI.hbox(6)
	h.add_child(UI.expand(UI.label(a, 14, PadHud.DIM)))
	var r := UI.label(b, 14, PadHud.TEXT)
	r.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(r)
	return h


func _fill_prompts() -> void:
	UI.clear(prompts)
	var list := []
	match cur:
		"items":
			list = [["A", "Use / Wear"], ["Y", "Give to…"], ["X", "Set buffer…"], ["R3", "Drop"]]
		"spells":
			list = [["A", "Cast"], ["X", "Set buffer…"]]
	list += [["LB RB", "Tab"], ["LT RT", "Other character"], ["B", "Back"]]
	for e in list:
		var row := UI.hbox(5)
		for k in String(e[0]).split(" "):
			row.add_child(PadHud.glyph(k, 14))
		var l := UI.label(String(e[1]), 14, PadHud.TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		prompts.add_child(row)


## Er en menu eller et spørgsmål fra arket åbent (Give to, buffer, Drop)? Så styrer det knapperne.
func busy() -> bool:
	for l in [sheets.item_list, sheets.spell_list]:
		if l == null or not is_instance_valid(l):
			continue
		for ch in l.get_children():
			if ch is Window and (ch as Window).visible:
				return true
	return false


## Controllerens knapper med arket åbent. LT/RT og B/L3 tager skærmen selv. true = brugt.
func handle(event: InputEvent) -> bool:
	var b := event as InputEventJoypadButton
	if b == null or not b.pressed:
		return false
	match b.button_index:
		JOY_BUTTON_LEFT_SHOULDER:
			step_tab(-1)
			return true
		JOY_BUTTON_RIGHT_SHOULDER:
			step_tab(1)
			return true
		JOY_BUTTON_Y:
			if cur == "items" and _list_ok(sheets.item_list):
				sheets.call("_item_give", sheets.item_list)
				return true
		JOY_BUTTON_RIGHT_STICK:
			if cur == "items" and _list_ok(sheets.item_list):
				sheets.call("_item_drop")
				return true
		JOY_BUTTON_X:
			_buffer_menu()
			return true
	return false


func _list_ok(l: ItemList) -> bool:
	return l != null and is_instance_valid(l) and l.is_visible_in_tree() and not l.get_selected_items().is_empty()


## X: læg den markerede ting eller besværgelse på en buffer (samme menu som højreklik).
func _buffer_menu() -> void:
	var kind := ""
	var id := ""
	var host: ItemList = null
	if cur == "items" and _list_ok(sheets.item_list):
		var r: Dictionary = sheets.call("_sel_item")
		if r.is_empty() or String(r["kind"]) == "hands":
			return
		id = String(r["id"])
		if not bool(sheets.call("_bufferable", id)):
			sheets.say_fn.call(Lang.t("Den ting kan ikke lægges på en buffer."))
			return
		kind = "item"
		host = sheets.item_list
	elif cur == "spells" and _list_ok(sheets.spell_list):
		id = String(sheets.call("_sel_spell"))
		kind = "spell"
		host = sheets.spell_list
	if id == "":
		return
	var pm: PopupMenu = sheets.call("_buffer_submenu", kind, id)
	pm.process_mode = Node.PROCESS_MODE_ALWAYS
	pm.popup_hide.connect(pm.queue_free, CONNECT_DEFERRED)
	host.add_child(pm)
	pm.popup(Rect2i(Vector2i(host.get_screen_position() + Vector2(40, 40)), Vector2i.ZERO))

extends Control
## General Store with the original's layout: Uncurse Items, Combine Items and
## Identify, Realign & Sell Items on the left; Buy Items on the right.

var msg_label: Label
var gold_label: Label
var buy_box: VBoxContainer
var buy_scroll: ScrollContainer
var buy_btn: Button
var _sel_row_btn: Button
## Controller navigation: the buttons on the left side, the rows in the Buy list etc.
var _nav_left: Array = []
var _nav_realign: Array = []
var _row_btns: Array = []
var buy_info_btn: Button
var exit_btn: Button
var buy_item: Label
var buy_cost: Label
var search: LineEdit
var selected_buy := ""
## The selected shelf: "u", "g", "n" or "e".
var selected_align := "u"
var cursed_opt: OptionButton
var cursed_rows: Array = []
var uncurse_cost: Label
var sell_opt: OptionButton
var sell_rows: Array = []
var _sell_char := ""   # the character the sell list was last filled for
## The store's window: drop an item from the bag here to sell it.
var store_win: Control
var uncurse_box: Control
var sell_box: Control
var _drag: Variant = null
var value_field: Label
var id_field: Label
var sheets: Sheets
var realign_btns := {}


func _ready() -> void:
	add_child(UI.desktop())
	# As in the original the character window stays on the left; Info is shown under Misc.
	sheets = Sheets.new()
	sheets.say_fn = say
	add_child(sheets)
	sheets.build()
	# The character window at the top left and the bag (Objects & Spells) below it, so you can see
	# what you have and can sell. If you pick an item in the bag, it is also picked under Sell.
	UI.place(sheets.char_win, 0.0, 0.0, 0.30, 0.55)
	add_child(sheets.char_win)
	UI.place(sheets.obj_win, 0.0, 0.55, 0.30, 1.0)
	add_child(sheets.obj_win)
	sheets.changed_fn = _refresh
	sheets.select_fn = func(k: int):
		if k >= 0 and k < sell_rows.size():
			sell_opt.select(k)
			_update_left()
	var pair := UI.centered_window("General Store")
	store_win = pair[1]
	# Move and resize like the town's windows (remembers the placement); can be squeezed narrow.
	pair[0].remove_child(store_win)
	pair[0].queue_free()
	UI.place(store_win, 0.32, 0.08, 0.98, 0.84)
	WinLayout.manage(store_win, "shop", "store")
	add_child(store_win)
	var root := UI.vbox(8)
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.window_body(pair[1]).add_child(root)
	var cols := UI.hbox(14)
	root.add_child(cols)

	# --- Left side ---
	var left := UI.vbox(10)
	left.custom_minimum_size.x = 250
	cols.add_child(left)

	var g1 := UI.group("Uncurse Items")
	uncurse_box = g1
	left.add_child(g1)
	var b1 := UI.group_body(g1)
	cursed_opt = _opt()
	cursed_opt.item_selected.connect(func(_i): _update_left())
	b1.add_child(_line("Item", cursed_opt))
	var r1 := UI.hbox(6)
	uncurse_cost = UI.field("", 60)
	r1.add_child(_cap("Cost"))
	r1.add_child(UI.expand(uncurse_cost))
	var uncurse_btn := UI.button("Uncurse", _uncurse, 90)
	r1.add_child(UI.access(uncurse_btn, "c"))
	b1.add_child(r1)

	var g2 := UI.group("Combine Items")
	left.add_child(g2)
	var cl := UI.hbox(6)
	cl.add_child(UI.expand(UI.wrap_label(Lang.t("Vælg tingen under Identificér, skift livssyn og sælg. Alle ens, fuldt identificerede ting lægges sammen."), 13, UI.DIM)))
	var combine_btn := UI.button("Combine", _combine, 100)
	cl.add_child(UI.access(combine_btn, "c"))
	UI.group_body(g2).add_child(cl)

	var g3 := UI.group("Identify, Realign & Sell Items")
	sell_box = g3
	left.add_child(g3)
	var b3 := UI.group_body(g3)
	sell_opt = _opt()
	sell_opt.item_selected.connect(func(_i): _update_left())
	b3.add_child(_line("Item", sell_opt))
	value_field = UI.field("", 60)
	b3.add_child(_line("Value", value_field))
	var r3 := UI.hbox(6)
	for a in ["G", "N", "E"]:
		var ab := UI.button(a, _realign.bind(a.to_lower()), 30)
		ab.tooltip_text = "Realign"
		realign_btns[a.to_lower()] = ab
		r3.add_child(ab)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r3.add_child(sp)
	var sinfo := UI.button("Info", _sell_info, 80)
	var sell_btn := UI.button("Sell", _sell, 80)
	r3.add_child(UI.access(sinfo, "n"))
	r3.add_child(UI.access(sell_btn, "s"))
	b3.add_child(r3)
	id_field = UI.field("", 60)
	var r4 := UI.hbox(6)
	r4.add_child(_cap("ID Cost"))
	r4.add_child(UI.expand(id_field))
	var id_btn := UI.button("ID", _identify, 80)
	r4.add_child(UI.access(id_btn, "i"))
	b3.add_child(r4)

	# --- Right side ---
	var g4 := UI.group("Buy Items")
	g4.custom_minimum_size.x = 300
	# The buy list fills the room the window gets (the window can be made larger and smaller).
	g4.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(g4.get_child(1) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(g4)
	var b4 := UI.group_body(g4)
	# The headings stand exactly above the numbers: the same width and spacing as the rows, and on
	# the right as much air as the list's edge and scroll bar take up (_sync_head).
	var head := UI.hbox(0)
	head.add_child(UI.expand(UI.label("Item", 14, UI.BAD)))
	for a in ["U", "G", "N", "E"]:
		var ch := UI.label(a, 14, UI.BAD)
		ch.custom_minimum_size.x = 30
		ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(ch)
	_head_pad = Control.new()
	head.add_child(_head_pad)
	b4.add_child(head)
	var scroll := ScrollContainer.new()
	buy_scroll = scroll
	# Controller/keyboard: the list scrolls along when the highlight moves down.
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 250
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.8, 0.8, 0.8)
	sb.border_color = UI.SHADOW
	sb.set_border_width_all(2)
	sb.set_content_margin_all(2)
	scroll.add_theme_stylebox_override("panel", UI.skinned_or("field", sb))
	b4.add_child(scroll)
	scroll.resized.connect(_sync_head)
	scroll.get_v_scroll_bar().visibility_changed.connect(_sync_head)
	_sync_head.call_deferred()
	buy_box = UI.vbox(0)
	buy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(buy_box)
	buy_item = UI.field("", 100)
	b4.add_child(_line("Item", buy_item))
	var r5 := UI.hbox(6)
	buy_cost = UI.field("", 60)
	r5.add_child(_cap("Cost"))
	r5.add_child(UI.expand(buy_cost))
	buy_btn = UI.button("BUY", _buy, 60)
	r5.add_child(UI.access(buy_btn, "b"))
	buy_info_btn = UI.button("INFO", _buy_info, 60)
	r5.add_child(UI.access(buy_info_btn, "f"))
	b4.add_child(r5)
	search = LineEdit.new()
	search.placeholder_text = Lang.t("skriv en del af navnet")
	var se := StyleBoxFlat.new()
	se.bg_color = UI.INFO_BG
	se.border_color = UI.SHADOW
	se.set_border_width_all(2)
	se.set_content_margin_all(4)
	search.add_theme_stylebox_override("normal", UI.skinned_or("field", se))
	search.add_theme_stylebox_override("focus", UI.skinned_or("field", se))
	search.text_changed.connect(func(_t): _fill_buy())
	b4.add_child(_line("Search for What?", search, 130))

	# --- Bottom ---
	var bottom := UI.hbox(10)
	root.add_child(bottom)
	gold_label = UI.label("", 14)
	bottom.add_child(gold_label)
	msg_label = UI.label("", 14, UI.GOOD)
	msg_label.clip_text = true
	bottom.add_child(UI.expand(msg_label))
	exit_btn = UI.button("EXIT", func(): Game.goto("town", {}), 120)
	bottom.add_child(UI.access(exit_btn, "x"))
	_nav_left = [cursed_opt, uncurse_btn, combine_btn, sell_opt, sell_btn, id_btn, exit_btn]
	_nav_realign = [realign_btns["g"], realign_btns["n"], realign_btns["e"], sinfo, sell_btn]
	_refresh()


func _opt() -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.clip_text = true
	# Otherwise the button (and the whole store window) gets wider when a long name comes on the list.
	o.fit_to_longest_item = false
	o.custom_minimum_size.x = 120
	var st := StyleBoxFlat.new()
	st.bg_color = UI.INFO_BG
	st.border_color = UI.SHADOW
	st.set_border_width_all(2)
	st.content_margin_left = 6
	st.content_margin_right = 22
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	var ost: StyleBox = st
	if UI.skinned:
		ost = UI.skin_box("field", [8, 8, 8, 8], [6, 3, 22, 3])
	for n in ["normal", "hover", "pressed"]:
		o.add_theme_stylebox_override(n, ost)
	return o


func _cap(text: String, w: int = 64) -> Label:
	var l := UI.label(text, 14)
	l.custom_minimum_size.x = w
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _line(text: String, c: Control, w: int = 64) -> HBoxContainer:
	var r := UI.hbox(6)
	r.add_child(_cap(text, w))
	r.add_child(UI.expand(c))
	return r


func say(text: String, good: bool = true) -> void:
	msg_label.text = text
	msg_label.tooltip_text = text
	msg_label.add_theme_color_override("font_color", UI.GOOD if good else UI.BAD)


## Gold is taken from the character and then from the bank, as in the original.
func _funds() -> int:
	return Game.gold + Game.bank_gold


func _pay(amount: int) -> bool:
	if _funds() < amount:
		say("Not Enough Gold!", false)
		return false
	var hand := mini(amount, Game.gold)
	Game.gold -= hand
	Game.bank_gold -= amount - hand
	return true


func _refresh() -> void:
	if sheets:
		sheets.refresh()
	var c := Game.active_char()
	gold_label.text = "%s – Gold: %s   Bank: %s" % [c.get("name", "?"), Game.fmt(Game.gold), Game.fmt(Game.bank_gold)]
	# cursed items the character is wearing
	var keep_c := cursed_opt.selected
	cursed_opt.clear()
	cursed_rows = []
	for slot in DB.SLOTS:
		if c.get("cursed", {}).get(slot, false):
			cursed_rows.append(slot)
			# Under the name the character knows that exact copy by.
			cursed_opt.add_item(Game.label_for_level(String(c.get(slot, "")), Game.worn_id_level(c, slot)))
	if cursed_rows.is_empty():
		cursed_opt.add_item(Lang.t("(ingen forbandede ting)"))
	cursed_opt.select(clampi(keep_c, 0, cursed_opt.item_count - 1))
	# the bag
	var keep_s := sell_opt.selected
	sell_opt.clear()
	sell_rows = []
	# The same numbers as in the bag (Hands and what you wear come first).
	var first := 2
	for slot in DB.SLOTS:
		if String(c.get(slot, "")) != "":
			first += 1
	for k in Game.bag.size():
		sell_rows.append(String(Game.bag[k]))
		sell_opt.add_item("%d. %s" % [first + k, Game.item_label_at(Game.active_char(), k)])
	if sell_rows.is_empty():
		sell_opt.add_item(Lang.t("(tasken er tom)"))
		sell_opt.select(0)
	elif keep_s < 0 or String(c.get("name", "")) != _sell_char:
		# Nothing is selected until you pick an item yourself (also after changing character).
		sell_opt.select(-1)
	else:
		sell_opt.select(clampi(keep_s, 0, sell_opt.item_count - 1))
	_sell_char = String(c.get("name", ""))
	_update_left()
	_fill_buy()


func _update_left() -> void:
	var c := Game.active_char()
	uncurse_cost.text = ""
	if not cursed_rows.is_empty():
		var slot := String(cursed_rows[clampi(cursed_opt.selected, 0, cursed_rows.size() - 1)])
		uncurse_cost.text = Game.fmt(_uncurse_price(String(c.get(slot, ""))))
	var id := _sel_sell()
	value_field.text = Game.fmt(_sell_price(id)) if id != "" else ""
	if id != "" and Game.sold_by_charge(id) and _sel_idl() >= 3:
		var ch := Game.charges_at(c, _sel_k())
		var full := Game.full_charges(id)
		if ch > full:
			value_field.text += " (%d->%d)" % [ch, ch - full]
	var known := id != "" and _sel_idl() >= 3
	for a in realign_btns:
		realign_btns[a].disabled = not known or not Game.can_realign(id, a)
		if known and Game.can_realign(id, a):
			realign_btns[a].tooltip_text = "Realign: %s gold" % Game.fmt(Game.realign_cost(id, a))
	id_field.text = ""
	if id != "":
		id_field.text = "Completely Identified" if _sel_idl() >= 3 else Game.fmt(_id_price(id))


## Drag and drop: an item from the bag dropped over the store's window is sold (like Sell).
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		_drag = get_viewport().gui_get_drag_data()
	elif what == NOTIFICATION_DRAG_END:
		var d: Variant = _drag
		_drag = null
		set_deferred("_drag_ev", null)
		if not ItemDrag.is_item(d) or get_viewport().gui_is_drag_successful():
			return
		if not _over(store_win):
			return
		# Each box accepts its kind: Uncurse gets items you wear; otherwise the item is picked for Sell/ID/Realign.
		if _over(uncurse_box):
			uncurse_dragged(d)
		elif ItemDrag.is_worn(d):
			say("Unequip the item first to sell or identify it.", false)
		else:
			sell_dragged(d)


## The mouse's last position during the drag (from the mouse events themselves, so it also works in tests).
var _drag_ev: InputEventMouse


func _over(box: Control) -> bool:
	if box == null or not box.is_visible_in_tree():
		return false
	if _drag_ev == null:
		return box.get_global_rect().has_point(box.get_global_mouse_position())
	var at: Vector2 = (box.make_input_local(_drag_ev) as InputEventMouse).position
	return Rect2(Vector2.ZERO, box.size).has_point(at)


func uncurse_dragged(d: Dictionary) -> void:
	var c := ItemDrag.source(d)
	if c.is_empty() or c != Game.active_char():
		say("Only the active character can use the store.", false)
		return
	var slot := String(d.get("slot", ""))
	var at := cursed_rows.find(slot)
	if slot == "" or at < 0:
		say("That item is not cursed.", false)
		return
	cursed_opt.select(at)
	_update_left()
	cursed_opt.grab_focus()
	say(Lang.t("%s er valgt. Tryk Fjern forbandelse.") % Game.label_for_level(String(d["id"]), Game.worn_id_level(c, slot)).get_slice(" (", 0))


func sell_dragged(d: Dictionary) -> void:
	var c := ItemDrag.source(d)
	if c.is_empty() or c != Game.active_char():
		say("Only the active character can use the store.", false)
		return
	var k := int(d["k"])
	if k < 0 or k >= sell_rows.size():
		return
	# Only pick the item in the Identify, Realign & Sell box; the player presses ID/Sell/Realign themselves.
	sell_opt.select(k)
	_update_left()
	sell_opt.grab_focus()
	say(Lang.t("%s er valgt. Tryk Sælg, ID eller Skift livssyn.") % Game.item_label(String(sell_rows[k])).get_slice(" (", 0))


func _sel_sell() -> String:
	if sell_rows.is_empty() or sell_opt.selected < 0:
		return ""
	return String(sell_rows[clampi(sell_opt.selected, 0, sell_rows.size() - 1)])


func _shop_items() -> Array:
	var out := []
	for id in DB.ITEMS:
		var it: Dictionary = DB.ITEMS[id]
		if it.get("variant", false):
			continue
		# Only the original's items. The mod's old test potions (500/800 gold) do not exist in Mordor
		# and made healing far too cheap; the original's Potion of Healing costs over 100,000.
		if not it.get("mordor", false):
			continue
		var st := Game.stock_of(id)
		if int(st["u"]) + int(st["g"]) + int(st["n"]) + int(st["e"]) > 0:
			out.append(id)
	# As in the original: by type, then level (the store's fixed goods first), then number.
	out.sort_custom(func(a, b):
		var ia: Dictionary = DB.ITEMS[a]
		var ib: Dictionary = DB.ITEMS[b]
		var ka := [int(ia.get("itype", 99)), int(ia.get("level", 0)), int(ia.get("rid", 9999))]
		var kb := [int(ib.get("itype", 99)), int(ib.get("level", 0)), int(ib.get("rid", 9999))]
		for k in 3:
			if int(ka[k]) != int(kb[k]):
				return int(ka[k]) < int(kb[k])
		return false)
	return out


## The original's shelves: fixed goods show the price, the others the count per U G N E.
var _head_pad: Control


func _sync_head() -> void:
	if buy_scroll == null or _head_pad == null:
		return
	var vb := buy_scroll.get_v_scroll_bar()
	var st := buy_scroll.get_theme_stylebox("panel")
	var w := st.get_margin(SIDE_RIGHT) if st != null else 0.0
	if vb.visible:
		w += vb.size.x
	_head_pad.custom_minimum_size.x = w


func _fill_buy() -> void:
	UI.clear(buy_box)
	_sel_row_btn = null
	_row_btns = []
	var c := Game.active_char()
	var q := search.text.strip_edges().to_lower()
	for id in _shop_items():
		var it: Dictionary = DB.ITEMS[id]
		if q != "" and not String(it["name"]).to_lower().contains(q):
			continue
		var usable := c.has("name") and Game.usable_by(c, id)
		var fixed: bool = int(it.get("level", 0)) == 0 or not it.get("mordor", false)
		var row := UI.hbox(0)
		var sel: bool = id == selected_buy
		# Like the original (fn11B6): bold text = something the active character can use.
		var col := Color.WHITE if sel else UI.TEXT
		var b := _cell(String(it["name"]), col, sel, HORIZONTAL_ALIGNMENT_LEFT, usable)
		# The item's icon (from Mordor II), as in the second game.
		if Display.item_icons():
			b.icon = MordorPics.item_icon(String(id))
		b.add_theme_constant_override("icon_max_width", 30)
		b.custom_minimum_size.y = 32
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick_buy.bind(id, ""))
		if sel:
			_sel_row_btn = b
		_row_btns.append(b)
		row.add_child(b)
		var st := Game.stock_of(id)
		if fixed and int(st["u"]) > 0:
			var pb := _cell(Game.fmt(Game.store_price(id, "u")), col, sel, HORIZONTAL_ALIGNMENT_RIGHT, usable)
			pb.custom_minimum_size.x = 70
			pb.pressed.connect(_pick_buy.bind(id, "u"))
			pb.set_meta("pad_skip", true)
			row.add_child(pb)
		else:
			for a in ["u", "g", "n", "e"]:
				var on: bool = sel and a == selected_align
				var cb := _cell(str(int(st[a])), Color.WHITE if on else (UI.TITLE if sel else col), on,
					HORIZONTAL_ALIGNMENT_CENTER, usable)
				cb.custom_minimum_size.x = 30
				cb.disabled = int(st[a]) <= 0
				cb.pressed.connect(_pick_buy.bind(id, a))
				cb.set_meta("pad_skip", true)
				row.add_child(cb)
		buy_box.add_child(row)
	_update_buy_fields()
	_pad_nav()


## Fixed controller directions, so up/down follows the list and does not jump to the left side.
func _pad_nav() -> void:
	if _nav_left.is_empty():
		return
	Pad.chain(_nav_left)
	Pad.row(_nav_realign)
	for b in _nav_realign:
		Pad.link(b, SIDE_TOP, sell_opt)
		Pad.link(b, SIDE_BOTTOM, _nav_left[5])
	var target: Control = _sel_row_btn if _sel_row_btn != null else (_row_btns[0] if not _row_btns.is_empty() else buy_btn)
	for c in _nav_left.slice(0, 6) + [_nav_realign[4]]:
		Pad.link(c, SIDE_RIGHT, target)
	Pad.chain(_row_btns + [buy_btn, search, exit_btn])
	for b in _row_btns:
		Pad.link(b, SIDE_LEFT, _nav_left[2])
		Pad.link(b, SIDE_RIGHT, b)
	var back: Control = _sel_row_btn if _sel_row_btn != null else (_row_btns.back() if not _row_btns.is_empty() else search)
	Pad.link(buy_btn, SIDE_TOP, back)
	Pad.link(buy_btn, SIDE_LEFT, _nav_left[2])
	Pad.row([buy_btn, buy_info_btn])
	Pad.link(buy_info_btn, SIDE_TOP, back)
	Pad.link(buy_info_btn, SIDE_BOTTOM, search)
	Pad.link(exit_btn, SIDE_LEFT, _nav_left[5])


func _cell(text: String, col: Color, sel: bool, align: int, bold: bool) -> Button:
	var b := Button.new()
	# Not flat: a flat button does not draw its background, so the selected row only got white text.
	b.flat = false
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 24
	b.text = text
	b.alignment = align
	b.clip_text = true
	var st := StyleBoxFlat.new()
	st.bg_color = UI.TITLE if sel else Color(0, 0, 0, 0)
	st.content_margin_left = 6
	st.content_margin_right = 6
	for n in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(n, st)
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(n, col)
	b.add_theme_font_size_override("font_size", 15)
	if bold:
		b.add_theme_font_override("font", _bold_font(b))
	return b


var _bold: FontVariation


func _bold_font(c: Control) -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = c.get_theme_default_font()
		_bold.variation_embolden = 0.9
	return _bold


func _update_buy_fields() -> void:
	if selected_buy == "":
		buy_item.text = ""
		buy_cost.text = ""
		return
	var n := Game.stock_count(selected_buy, selected_align)
	buy_item.text = String(DB.ITEMS[selected_buy]["name"])
	buy_cost.text = "%d(%s)   %s" % [n, selected_align, Game.fmt(Game.store_price(selected_buy, selected_align))]


func _pick_buy(id: String, a: String) -> void:
	selected_buy = id
	if a == "":
		# The first shelf with goods, preferably the character's own alignment.
		var me := String(Game.ALIGN_SHORT.get(String(Game.active_char().get("align", "neutral")), "n"))
		a = ""
		for cand in ["u", me, "g", "n", "e"]:
			if Game.stock_count(id, cand) > 0:
				a = cand
				break
		if a == "":
			a = "u"
	selected_align = a
	_fill_buy()
	# With a controller: A on an item moves the highlight to BUY. Up from BUY goes back to the item.
	if Pad.active and buy_btn != null:
		call_deferred("_pad_to_buy")


func _pad_to_buy() -> void:
	if _sel_row_btn != null and is_instance_valid(_sel_row_btn):
		buy_scroll.ensure_control_visible(_sel_row_btn)
	buy_btn.grab_focus()


func _buy_id() -> String:
	return Game.variant_of(selected_buy, selected_align)


func _sell_price(id: String) -> int:
	var k := _sel_k()
	var ch := Game.charges_at(Game.active_char(), k) if k >= 0 else -1
	return Game.store_sell_price(id, _sel_idl(), ch)


func _id_price(id: String) -> int:
	return Game.identify_fee(id, _sel_idl())


## The slot in the bag picked for sale, and how well that exact item is identified.
func _sel_k() -> int:
	if sell_rows.is_empty() or sell_opt.selected < 0:
		return -1
	return clampi(sell_opt.selected, 0, sell_rows.size() - 1)


func _sel_idl() -> int:
	var k := _sel_k()
	return Game.id_level_at(Game.active_char(), k) if k >= 0 else 3


## uncurseFee (FRMCTYS.BAS:767-769): (0,8 × pris) / 0,5, rundet half-to-even.
func _uncurse_price(id: String) -> int:
	if id == "" or not DB.ITEMS.has(id):
		return 0
	return Game.round_even(0.8 * float(DB.ITEMS[id]["price"]) / 0.5)


func _realign(a: String) -> void:
	var id := _sel_sell()
	if id == "":
		return
	if _sel_idl() < 3 or not Game.can_realign(id, a):
		say("This item cannot be realigned to that alignment.", false)
		return
	if not _pay(Game.realign_cost(id, a)):
		return
	var nid := Game.variant_of(Game.base_of(id), a)
	Game.replace_item(Game.active_char(), _sel_k(), nid)
	Sound.play("MAGIC2")
	say("The item is now %s." % {"g": "Good", "n": "Neutral", "e": "Evil"}[a])
	Game.save_game()
	_refresh()


func _identify() -> void:
	var id := _sel_sell()
	var k := _sel_k()
	if id == "" or _sel_idl() >= 3:
		return
	if not _pay(_id_price(id)):
		return
	var nl := _sel_idl() + 1
	Game.set_id_level_at(Game.active_char(), k, nl)
	if nl >= 3:
		var cursed := Lang.t("  Den er FORBANDET!") if Game.is_cursed(id) else ""
		say(Lang.t("Det er %s.%s") % [Game.item_desc(id), cursed], cursed == "")
	else:
		say("%s: %s." % [Game.label_for_level(id, nl), Game.ID_LEVEL_NAMES[nl]])
	Game.save_game()
	_refresh()


func _uncurse() -> void:
	if cursed_rows.is_empty():
		return
	var c := Game.active_char()
	var slot := String(cursed_rows[clampi(cursed_opt.selected, 0, cursed_rows.size() - 1)])
	var id := String(c.get(slot, ""))
	if not _pay(_uncurse_price(id)):
		return
	c["cursed"].erase(slot)
	if id != "":
		# FRMCTYS.BAS:310-319: the item comes back into the bag fully identified and is entered into
		# the library, and it keeps the charges it had (before, it came back fully charged).
		if not c.has("eqidl"):
			c["eqidl"] = {}
		c["eqidl"][slot] = 3
		Game.unwear(c, slot)
		Game.learn_item(id, 3)
		Game.lib_file_item(c, id, 3)
		c["mp"] = mini(int(c["mp"]), Game.max_mp_total(c))
	c[slot] = ""
	Sound.play("MAGIC2")
	say("Item has been separated from you.")
	Game.save_game()
	_refresh()


func _buy() -> void:
	if selected_buy == "" or Game.stock_count(selected_buy, selected_align) <= 0:
		return
	if Game.pack_full(Game.active_char()):
		say("No free slots!", false)
		return
	var price := Game.store_price(selected_buy, selected_align)
	if not _pay(price):
		return
	var id := _buy_id()
	Game.store_take(selected_buy, selected_align)
	Game.add_charges(Game.active_char(), id, Game.full_charges(id), 3)
	Game.bag.append(id)
	Game.known_items[id] = true
	say("Slot #%d now contains your %s." % [Game.bag.size(), DB.ITEMS[id]["name"]])
	Game.save_game()
	_refresh()


func _buy_info() -> void:
	if selected_buy != "":
		sheets.show_item(_buy_id(), true)


func _sell_info() -> void:
	var id := _sel_sell()
	if id == "":
		return
	sheets.show_item(id, _sel_idl() >= 3, _sel_idl())


func _sell() -> void:
	var id := _sel_sell()
	var i := _sel_k()
	if id == "" or i < 0:
		return
	if Game.is_guild_item(id):
		say("Cannot sell Guild-Issued Items!", false)
		return
	var price := _sell_price(id)
	var c := Game.active_char()
	var ch := Game.charges_at(c, i)
	var full := Game.full_charges(id)
	if Game.sold_by_charge(id) and ch > full:
		# a whole item's charges are bought; the rest stay in the bag (Store.cs 1061-1066)
		Game.set_charges_at(c, i, ch - full)
		Game.store_put(id)
	else:
		Game.remove_item_at(c, i)
		if not (Game.sold_by_charge(id) and ch < full):
			Game.store_put(id)
	Game.gold += price
	say(Lang.t("Du sælger %s for %s guld.") % [Game.item_label(id).get_slice(" (", 0), Game.fmt(price)])
	Game.save_game()
	_refresh()


## Combine Items: all copies of the selected item are poured together (the charges are added up).
func _combine() -> void:
	var id := _sel_sell()
	if id == "":
		return
	var t := Game.combine_items(Game.active_char(), id)
	if t != "":
		say(t, not t.begins_with("Item"))
	Game.save_game()
	_refresh()


## The F keys and Ctrl+letter change tabs, as in town.
func _input(event: InputEvent) -> void:
	if _drag != null and event is InputEventMouse:
		_drag_ev = event
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and sheets != null and sheets.handle_key(k):
		get_viewport().set_input_as_handled()


# --- Controller (PadBuilding) -----------------------------------------------------------

var _pad_al := {}   # item -> chosen shelf (u/g/n/e) under Buy
var _pad_ra := {}   # the bag's slot -> new alignment under Realign


func pad_tabs() -> Array:
	return [["buy", "Buy"], ["sell", "Sell & Identify"], ["realign", "Realign"], ["uncurse", "Uncurse"]]


## Categories under Buy (LT/RT): id, title, the icon's item type and the item types they hold
## (Game.ITEM_TYPE_NAMES). "all" holds everything.
const PAD_CATS := [
	["all", "All", 32, []],
	["weapons", "Weapons", 3, [0, 1, 2, 3, 4, 5, 6, 7]],
	["armor", "Armor", 10, [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]],
	["jewelry", "Jewelry", 21, [21, 22]],
	["potions", "Potions", 23, [23]],
	["scrolls", "Scrolls", 24, [24]],
	["books", "Books", 25, [25]],
	["other", "Other items", 27, [26, 27, 28, 29, 30, 31, 32, 33, 34]],
]
var _pad_cat := "all"


static func _pad_cat_of(id: String) -> String:
	var t := int(DB.ITEMS[id].get("itype", -1))
	for e in PAD_CATS:
		if (e[3] as Array).has(t):
			return String(e[0])
	return "other"


## Only categories the store has something in right now.
func pad_cats(tab: String) -> Array:
	if tab != "buy":
		return []
	var have := {"all": true}
	for id in _shop_items():
		have[_pad_cat_of(id)] = true
	if not have.has(_pad_cat):
		_pad_cat = "all"   # the last item in the category was bought
	var out := []
	for e in PAD_CATS:
		if have.has(e[0]):
			out.append([e[0], e[1], MordorPics.own_item_icon({"itype": e[2]}, "", true)])
	return out


func pad_cat() -> String:
	return _pad_cat


func pad_set_cat(id: String) -> void:
	_pad_cat = id


func _pad_shelves(id: String) -> Array:
	var st := Game.stock_of(id)
	return ["u", "g", "n", "e"].filter(func(a): return int(st[a]) > 0)


func _pad_shelf(id: String) -> String:
	var sh := _pad_shelves(id)
	var a := String(_pad_al.get(id, ""))
	if sh.has(a):
		return a
	var me := String(Game.ALIGN_SHORT.get(String(Game.active_char().get("align", "neutral")), "n"))
	for cand in ["u", me, "g", "n", "e"]:
		if sh.has(cand):
			return cand
	return "u"


func _pad_targets(id: String) -> Array:
	return ["g", "n", "e"].filter(func(a): return Game.can_realign(id, a))


func pad_rows(tab: String) -> Array:
	var c := Game.active_char()
	var out := []
	match tab:
		"buy":
			var ids := _shop_items()
			var types := {}
			if _pad_cat != "all":
				ids = ids.filter(func(i): return _pad_cat_of(i) == _pad_cat)
				for id in ids:
					types[int(DB.ITEMS[id].get("itype", 99))] = true
			# All: by name. A category with several types (swords, axes ...): by type, then name.
			var by_type := types.size() > 1
			ids.sort_custom(func(a, b):
				var ta := int(DB.ITEMS[a].get("itype", 99))
				var tb := int(DB.ITEMS[b].get("itype", 99))
				if by_type and ta != tb:
					return ta < tb
				return String(DB.ITEMS[a]["name"]).naturalnocasecmp_to(String(DB.ITEMS[b]["name"])) < 0)
			for id in ids:
				var a := _pad_shelf(id)
				var r := {"text": String(DB.ITEMS[id]["name"]), "key": id, "id": id,
					"icon": MordorPics.item_icon(String(id)), "dim": not (c.has("name") and Game.usable_by(c, id)),
					"sub": "%s  %s" % [a.to_upper(), Game.fmt(Game.store_price(id, a))]}
				if by_type:
					r["group"] = int(DB.ITEMS[id].get("itype", 99))
				if _pad_shelves(id).size() > 1:
					var iid: String = id
					r["adjust"] = func(d: int):
						var sh := _pad_shelves(iid)
						_pad_al[iid] = sh[posmod(sh.find(_pad_shelf(iid)) + d, sh.size())]
				out.append(r)
		"sell", "realign":
			for k in Game.bag.size():
				var id := String(Game.bag[k])
				var lv := Game.id_level_at(c, k)
				var r := {"text": Game.item_label_at(c, k), "k": k, "key": "%d%s" % [k, id],
					"icon": MordorPics.item_icon(id, lv < 2)}
				if tab == "sell":
					r["sub"] = Game.fmt(Game.store_sell_price(id, lv, Game.charges_at(c, k)))
				else:
					var tg := _pad_targets(id)
					if lv < 3 or tg.is_empty():
						r["dim"] = true
					else:
						var to := String(_pad_ra.get(k, ""))
						if not tg.has(to):
							to = String(tg[0])
						r["sub"] = "→ %s  %s" % [to.to_upper(), Game.fmt(Game.realign_cost(id, to))]
						var kk := k
						r["adjust"] = func(d: int):
							var t2 := _pad_targets(String(Game.bag[kk]))
							var cur := String(_pad_ra.get(kk, t2[0]))
							_pad_ra[kk] = t2[posmod(t2.find(cur) + d, t2.size())]
				out.append(r)
		"uncurse":
			for i in cursed_rows.size():
				var slot := String(cursed_rows[i])
				var id := String(c.get(slot, ""))
				out.append({"text": Game.label_for_level(id, Game.worn_id_level(c, slot)), "i": i, "key": slot,
					"icon": MordorPics.item_icon(id), "sub": Game.fmt(_uncurse_price(id))})
	return out


func pad_detail(tab: String, r: Dictionary) -> Variant:
	var c := Game.active_char()
	if r.is_empty():
		return {"buy": "", "sell": Lang.t("(tasken er tom)"), "realign": Lang.t("(tasken er tom)"),
			"uncurse": Lang.t("(ingen forbandede ting)")}.get(tab, "")
	match tab:
		"buy":
			var id := String(r["id"])
			var st := Game.stock_of(id)
			var a := _pad_shelf(id)
			var head := "[b]%s[/b]\n%s: %s   U %d  G %d  N %d  E %d" % [DB.ITEMS[id]["name"], tr("Cost"),
				Game.fmt(Game.store_price(id, a)), int(st["u"]), int(st["g"]), int(st["n"]), int(st["e"])]
			return PadBuilding.item_card(Game.variant_of(id, a), true, -1, head)
		"sell", "realign":
			var k := int(r["k"])
			var id := String(Game.bag[k])
			var lv := Game.id_level_at(c, k)
			var head := "%s: %s" % [tr("Value"), Game.fmt(Game.store_sell_price(id, lv, Game.charges_at(c, k)))]
			if lv < 3:
				head += "   ID: %s" % Game.fmt(Game.identify_fee(id, lv))
			return PadBuilding.item_card(id, lv >= 3, lv, head)
		"uncurse":
			var slot := String(cursed_rows[int(r["i"])])
			return PadBuilding.item_card(String(c.get(slot, "")), true, -1,
				"%s: %s" % [tr("Cost"), Game.fmt(_uncurse_price(String(c.get(slot, ""))))])
	return ""


func pad_actions(tab: String, r: Dictionary) -> Array:
	if r.is_empty():
		return []
	match tab:
		"buy":
			var id := String(r["id"])
			return [["A", "Buy", func():
				selected_buy = id
				selected_align = _pad_shelf(id)
				_buy()]]
		"sell":
			var k := int(r["k"])
			var out := [["A", "Sell", func(): _pad_pick(k); _sell()]]
			if Game.id_level_at(Game.active_char(), k) < 3:
				out.append(["X", "Identify", func(): _pad_pick(k); _identify()])
			out.append(["Y", "Combine", func(): _pad_pick(k); _combine()])
			return out
		"realign":
			if r.get("dim", false):
				return []
			var k := int(r["k"])
			var tg := _pad_targets(String(Game.bag[k]))
			var to := String(_pad_ra.get(k, tg[0]))
			if not tg.has(to):
				to = String(tg[0])
			return [["A", "Realign", func(): _pad_pick(k); _realign(to)]]
		"uncurse":
			var i := int(r["i"])
			return [["A", "Uncurse", func(): cursed_opt.select(i); _uncurse()]]
	return []


func _pad_pick(k: int) -> void:
	sell_opt.select(k)
	_sell_char = String(Game.active_char().get("name", ""))


func pad_message() -> String:
	return msg_label.text

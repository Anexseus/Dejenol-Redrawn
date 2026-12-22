class_name PadBuilding
extends Control
## The controller screen for the town's buildings: tabs (LB/RB), a list (up/down, left/right jumps
## to the next initial letter or changes an amount), details on the right and the buttons A/X/Y/R3 at the bottom.
## The building (host) provides the content:
##   pad_tabs() -> [[id, title], ...]
##   pad_rows(tab) -> [{"text", "sub", "icon", "dim", "col", "adjust": Callable(d), "key"}, ...]
##   pad_detail(tab, row) -> String (BBCode)
##   (optional) pad_list_ratio() -> float: the list's width compared to the details (default 1.15)
##   pad_actions(tab, row) -> [[knap, tekst, Callable], ...]   (knap: "A", "X", "Y", "R3")
##   pad_back() -> bool   (optional: B undoes something in the building instead of leaving)
##   pad_message() -> String  (optional: the building's latest message)
##   pad_gold() -> bool  (optional: false hides the gold on the sign, for example in Options and the manual)
##   pad_start_key(tab) -> Variant  (optional: the row that is highlighted when the screen opens)
##   pad_no_alpha()  (optional: the list is not alphabetical, so ◀▶ does not jump to the next letter)
##   pad_no_chars()  (optional: if it exists, "LT RT Other character" is not shown)
##   pad_page(tab) -> Control or null  (optional: one full-width page instead of list and details)
##   pad_row_h() -> int  (optional: row height, ROW_H by default)
##   pad_cats(tab) -> [[id, title, icon], ...]  (optional: categories over the list, changed with LT/RT;
##       Y then changes character instead). pad_set_cat(id) picks one, pad_cat() is the current one.
##   pad_sections(tab) -> [[id, title], ...]  (optional: headings in the list. Every row then has the
##       "section" it belongs to, in the same order, and left/right jumps between the sections)
##   A row may have "group": then left/right jumps to the next group instead of the next letter.
## Pictures: own_art/ui/pad/panel_dark, row_selected, tab_plate, title_plaque (otherwise drawn with code).

const ROW_H := 46
## Indent in the rows, so the icon and name stay inside the highlight's gold tip.
const ROW_PAD_L := 44
const ROW_PAD_R := 30
var host: Node
var tabs: Array = []
var tab := ""
var rows: Array = []
var sel := 0
var _sel_key := {}
var title_lbl: Label
var gold_lbl: Label
var tab_row: HBoxContainer
var list_box: VBoxContainer
var row_ctrls: Array[Control] = []   # one per row; list_box also holds the section headings
var _heads := {}                     # section id -> its heading
var _to_head := false                # after a jump: put the section's heading at the top
var list_scroll: ScrollContainer
var cat_row: HBoxContainer         # categories (pad_cats) over the list
var cats: Array = []
var detail: RichTextLabel
var body_box: HBoxContainer        # list and details
var page_panel: PanelContainer     # the full-width page (pad_page), shown instead of body_box
var page_scroll: ScrollContainer
var detail_box: VBoxContainer
var detail_pic: TextureRect   # pad_detail_pic(tab, row) -> Texture2D (valgfri), over teksten
var msg_lbl: Label
var prompts: HBoxContainer
var _actions: Array = []
var _repeat := 0.0
var _held_dir := 0
var _tex_keep: Array = []
## Row icons not loaded yet: row -> TextureRect. A few are loaded per frame,
## nearest the highlight first, so long lists (Seer) open right away.
var _icon_wait := {}
## The first time the list is filled, host.pad_start_key(tab) is highlighted if it exists (for example your own guild).
var _start_pending := true
const ICONS_PER_FRAME := 8


func setup(h: Node, title: String, pic: String) -> void:
	host = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 46)
	margin.add_theme_constant_override("margin_top", 12)
	add_child(margin)
	var v := UI.vbox(8)
	margin.add_child(v)
	# The sign: picture, name, gold.
	var head := PanelContainer.new()
	var hb := PadHud.box2("title_plaque", 90, 24, [64, 14, 96, 14])
	head.add_theme_stylebox_override("panel", hb if hb != null else _flat(Color(0.07, 0.045, 0.03, 0.985), 8))
	v.add_child(head)
	var hrow := UI.hbox(14)
	head.add_child(hrow)
	var tex := MordorPics.ui_texture(pic) if pic != "" else null
	if hb != null:
		# Without a picture the name must clear the sign's decorated left end.
		hb.content_margin_left = 64 if tex != null else 120
		hb.content_margin_top = 10
		hb.content_margin_bottom = 18
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(92, 66)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hrow.add_child(tr)
	title_lbl = UI.label(title, 30, UI.SKIN_TITLE)
	title_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title_lbl.add_theme_constant_override("outline_size", 6)
	title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hrow.add_child(UI.expand(title_lbl))
	var show_gold := not host.has_method("pad_gold") or bool(host.call("pad_gold"))
	var coin := PadHud.tex("coin") if show_gold else null
	if coin != null:
		var ct := TextureRect.new()
		ct.texture = coin
		ct.custom_minimum_size = Vector2(28, 28)
		ct.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ct.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hrow.add_child(ct)
	gold_lbl = UI.label("", 18, PadHud.TEXT)
	gold_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gold_lbl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	gold_lbl.visible = show_gold
	hrow.add_child(gold_lbl)
	# The tabs.
	tab_row = UI.hbox(8)
	v.add_child(tab_row)
	# List and details.
	var body := UI.hbox(14)
	v.add_child(UI.expand(body))
	body_box = body
	var lp := _panel()
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_stretch_ratio = float(host.call("pad_list_ratio")) if host.has_method("pad_list_ratio") else 1.15
	body.add_child(lp)
	list_scroll = ScrollContainer.new()
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lv := UI.vbox(6)
	lp.add_child(lv)
	cat_row = UI.hbox(4)
	cat_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_child(cat_row)
	lv.add_child(list_scroll)
	list_box = UI.vbox(2)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.add_child(list_box)
	var rp := _panel()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(rp)
	var rv := UI.vbox(8)
	rp.add_child(rv)
	detail_pic = TextureRect.new()
	detail_pic.custom_minimum_size = Vector2(0, 150)
	detail_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_pic.visible = false
	rv.add_child(detail_pic)
	detail = RichTextLabel.new()
	detail.bbcode_enabled = true
	detail.fit_content = false
	detail.scroll_active = true
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_theme_color_override("default_color", PadHud.TEXT)
	detail.add_theme_font_size_override("normal_font_size", 17)
	detail.add_theme_font_size_override("bold_font_size", 19)
	rv.add_child(detail)
	detail_box = UI.vbox(6)
	detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(detail_box)
	msg_lbl = UI.wrap_label("", 16, Color(1.0, 0.86, 0.5))
	msg_lbl.custom_minimum_size.x = 0
	rv.add_child(msg_lbl)
	page_panel = _panel()
	page_panel.visible = false
	v.add_child(UI.expand(page_panel))
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_panel.add_child(page_scroll)
	# The buttons.
	var pchip := PadHud.chip()
	pchip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(pchip)
	prompts = UI.hbox(18)
	# Fixed height, so the list does not jump when a line has no buttons (for example a grey menu line).
	prompts.custom_minimum_size.y = 28
	pchip.add_child(prompts)
	tabs = host.call("pad_tabs")
	tab = String(tabs[0][0]) if not tabs.is_empty() else ""
	refresh.call_deferred()


func _flat(c: Color, r: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.border_color = Color(0.55, 0.42, 0.22)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(r)
	sb.set_content_margin_all(12)
	return sb


func _panel() -> PanelContainer:
	var p := PanelContainer.new()
	var b := PadHud.box("panel_dark", 40, [24, 22, 24, 22])
	p.add_theme_stylebox_override("panel", b if b != null else _flat(Color(0.06, 0.04, 0.025, 0.985), 10))
	return p


## Redraw it all (after an action). The highlighted line is kept as far as possible.
func refresh() -> void:
	if host == null or not is_instance_valid(host):
		return
	tabs = host.call("pad_tabs")
	_fill_tabs()
	var keep: Variant = _row_key(sel)
	cats = host.call("pad_cats", tab) if host.has_method("pad_cats") else []
	_fill_cats()
	rows = host.call("pad_rows", tab)
	sel = clampi(sel, 0, maxi(0, rows.size() - 1))
	if keep != null:
		for i in rows.size():
			if _row_key(i) == keep:
				sel = i
				break
	if _start_pending:
		_start_pending = false
		if host.has_method("pad_start_key"):
			var want: Variant = host.call("pad_start_key", tab)
			for i in rows.size():
				if _row_key(i) == want:
					sel = i
	_fill_rows()
	_fill_page()
	_show_sel()


func _fill_page() -> void:
	var page: Control = host.call("pad_page", tab) if host.has_method("pad_page") else null
	var at := page_scroll.scroll_vertical
	UI.clear(page_scroll)
	page_panel.visible = page != null
	body_box.visible = page == null
	if page != null:
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page_scroll.add_child(page)
		page_scroll.set_deferred("scroll_vertical", at)


func _row_key(i: int) -> Variant:
	if i < 0 or i >= rows.size():
		return null
	var r: Dictionary = rows[i]
	return r.get("key", r.get("text", ""))


func _fill_tabs() -> void:
	UI.clear(tab_row)
	if tabs.size() > 1:
		tab_row.add_child(PadHud.glyph("LB", 14))
	for e in tabs:
		var on := String(e[0]) == tab
		var p := PanelContainer.new()
		var tb := PadHud.box2("tab_plate", 26, 16, [22, 7, 22, 7])
		if tb != null:
			tb.modulate_color = Color(1.25, 1.1, 0.8) if on else Color(0.75, 0.75, 0.75)
			p.add_theme_stylebox_override("panel", tb)
		else:
			var sb := _flat(Color(0.3, 0.2, 0.08, 0.95) if on else Color(0.08, 0.055, 0.035, 0.9), 6)
			sb.border_color = Color(1.0, 0.8, 0.4) if on else Color(0.4, 0.3, 0.16)
			sb.set_content_margin_all(6)
			sb.content_margin_left = 16
			sb.content_margin_right = 16
			p.add_theme_stylebox_override("panel", sb)
		var l := UI.label(String(e[1]), 17, UI.SKIN_TITLE if on else PadHud.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var ic: Texture2D = host.call("pad_tab_icon", String(e[0])) if host.has_method("pad_tab_icon") else null
		if ic != null:
			var th := UI.hbox(6)
			var tr := TextureRect.new()
			tr.texture = ic
			tr.custom_minimum_size = Vector2(26, 26)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			th.add_child(tr)
			th.add_child(l)
			p.add_child(th)
		else:
			p.add_child(l)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		var id := String(e[0])
		p.gui_input.connect(func(ev: InputEvent):
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_set_tab(id))
		tab_row.add_child(p)
	if tabs.size() > 1:
		tab_row.add_child(PadHud.glyph("RB", 14))


## The categories: icons only, and the chosen one also with its name, so they all fit over the list.
func _fill_cats() -> void:
	UI.clear(cat_row)
	cat_row.visible = not cats.is_empty()
	# LT/RT do not change character here, so the party strip must not say so.
	var town := _town("pad_strip_sides")
	if town != null:
		town.call("pad_strip_sides", cats.is_empty())
	if cats.is_empty():
		return
	var cur := String(host.call("pad_cat"))
	cat_row.add_child(PadHud.glyph("LT", 20))
	for e in cats:
		var id := String(e[0])
		var on := id == cur
		var p := PanelContainer.new()
		var sb := _flat(Color(0.3, 0.2, 0.08, 0.95) if on else Color(0.08, 0.055, 0.035, 0.6), 6)
		sb.border_color = Color(1.0, 0.8, 0.4) if on else Color(0.4, 0.3, 0.16, 0.7)
		sb.set_border_width_all(2 if on else 1)
		sb.set_content_margin_all(4)
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		p.add_theme_stylebox_override("panel", sb)
		p.tooltip_text = String(e[1])
		var h := UI.hbox(6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(h)
		var ic := PadHud.cut_out(e[2] as Texture2D)
		if ic != null:
			var tr := TextureRect.new()
			tr.texture = ic
			tr.custom_minimum_size = Vector2(30, 30)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.modulate = Color.WHITE if on else Color(0.85, 0.85, 0.85)
			h.add_child(tr)
		if on or ic == null:
			var l := UI.label(String(e[1]), 16, UI.SKIN_TITLE if on else PadHud.DIM)
			l.custom_minimum_size.y = 30
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(l)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.gui_input.connect(func(ev: InputEvent):
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				_set_cat.call_deferred(id))
		cat_row.add_child(p)
	cat_row.add_child(PadHud.glyph("RT", 20))


func _set_cat(id: String) -> void:
	if id == String(host.call("pad_cat")):
		return
	host.call("pad_set_cat", id)
	# Start at the top of the new list instead of following the old item.
	rows = []
	sel = 0
	refresh()


## LT/RT: the previous/next category. False when this tab has none (then they change character).
func step_cat(d: int) -> bool:
	if cats.is_empty():
		return false
	if _dialog_open():
		return true
	var cur := String(host.call("pad_cat"))
	var i := 0
	for k in cats.size():
		if String(cats[k][0]) == cur:
			i = k
	_set_cat(String(cats[posmod(i + d, cats.size())][0]))
	return true


func _fill_rows() -> void:
	UI.clear(list_box)
	_tex_keep.clear()
	_icon_wait.clear()
	row_ctrls.clear()
	_heads.clear()
	var secs: Array = host.call("pad_sections", tab) if host.has_method("pad_sections") else []
	if not secs.is_empty():
		_fill_sections(secs)
		return
	if rows.is_empty():
		list_box.add_child(UI.label(Lang.t("(intet her)"), 16, PadHud.DIM))
		return
	for i in rows.size():
		_add_row(i)


func _add_row(i: int) -> void:
	var p := _row_ctrl(i)
	row_ctrls.append(p)
	list_box.add_child(p)


## The rows under their headings. An empty section says so, instead of looking like it is missing.
func _fill_sections(secs: Array) -> void:
	for e in secs:
		var mine := range(rows.size()).filter(func(i): return rows[i].get("section") == e[0])
		var head := _section_head(String(e[1]), mine.size())
		_heads[e[0]] = head
		list_box.add_child(head)
		for i in mine:
			_add_row(i)
		if mine.is_empty():
			var m := MarginContainer.new()
			m.add_theme_constant_override("margin_left", ROW_PAD_L)
			m.add_child(UI.label(Lang.t("(intet her)"), 16, PadHud.DIM))
			list_box.add_child(m)


func _section_head(title: String, n: int) -> Control:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", ROW_PAD_R)
	m.add_theme_constant_override("margin_top", 10 if list_box.get_child_count() > 0 else 0)
	var h := UI.hbox(10)
	m.add_child(h)
	var l := UI.label("%s (%d)" % [Lang.msg(title), n], 17, UI.SKIN_TITLE)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(l)
	var line := ColorRect.new()
	line.color = Color(0.55, 0.42, 0.22, 0.8)
	line.custom_minimum_size.y = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.expand(line))
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return m


func _row_ctrl(i: int) -> Control:
	var r: Dictionary = rows[i]
	var p := PanelContainer.new()
	p.custom_minimum_size.y = int(host.call("pad_row_h")) if host.has_method("pad_row_h") else ROW_H
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_select(i)
			if mb.double_click:
				_do("A"))
	var h := UI.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var fn: Callable = r.get("icon_fn", Callable())
	if r.get("icon", null) != null or fn.is_valid():
		var tr := TextureRect.new()
		_icon_wait[i] = tr
		tr.custom_minimum_size = Vector2(28, 28)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(tr)
	var dim := bool(r.get("dim", false))
	var col: Color = r.get("col", PadHud.DIM.darkened(0.25) if dim else PadHud.TEXT)
	var l := UI.label(Lang.msg(String(r.get("text", ""))), 18, col)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	h.add_child(UI.expand(l))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if r.has("adjust"):
		h.add_child(PadHud.glyph("◀▶", 13))
	var sub := String(r.get("sub", ""))
	if sub != "":
		var sl := UI.label(Lang.msg(sub), 16, Color(1.0, 0.83, 0.42) if not dim else PadHud.DIM)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		h.add_child(sl)
	return p


func _paint_sel() -> void:
	for i in row_ctrls.size():
		var p := row_ctrls[i] as PanelContainer
		if i == sel:
			# The bar grows out around the row, so icons and text stay within the gold edge.
			var b := PadHud.box2("row_selected", 40, 14, [ROW_PAD_L, 0, ROW_PAD_R, 0])
			if b != null:
				p.add_theme_stylebox_override("panel", b)
			else:
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(0.45, 0.3, 0.08, 0.9)
				sb.border_color = Color(1.0, 0.82, 0.42)
				sb.set_border_width_all(2)
				sb.set_corner_radius_all(6)
				sb.content_margin_left = 10
				sb.content_margin_right = 10
				p.add_theme_stylebox_override("panel", sb)
		else:
			var sb := StyleBoxEmpty.new()
			sb.content_margin_left = ROW_PAD_L
			sb.content_margin_right = ROW_PAD_R
			p.add_theme_stylebox_override("panel", sb)


func _show_sel() -> void:
	_paint_sel()
	var r: Dictionary = rows[sel] if sel < rows.size() else {}
	var dres: Variant = host.call("pad_detail", tab, r)
	UI.clear(detail_box)
	if dres is Control:
		detail.visible = false
		detail_box.visible = true
		detail_box.add_child(dres)
	else:
		detail.visible = true
		detail_box.visible = false
		detail.text = Lang.msg(String(dres))
	detail_pic.texture = host.call("pad_detail_pic", tab, r) as Texture2D if host.has_method("pad_detail_pic") and not r.is_empty() else null
	detail_pic.visible = detail_pic.texture != null and detail.visible
	_actions = host.call("pad_actions", tab, r)
	gold_lbl.text = Lang.t("Guld: %s   Bank: %s") % [Game.fmt(Game.gold), Game.fmt(Game.bank_gold)]
	if host.has_method("pad_message"):
		msg_lbl.text = String(host.call("pad_message"))
	_fill_prompts()
	_scroll_to_sel.call_deferred()


func _scroll_to_sel() -> void:
	if sel >= row_ctrls.size():
		return
	var head: Control = _heads.get(rows[sel].get("section"))
	if head != null:
		if _to_head:
			list_scroll.scroll_vertical = int(head.position.y)
		elif sel == rows.size() - 1:   # an empty section may follow the last row
			list_scroll.scroll_vertical = int(list_box.size.y)
		elif sel == 0 or _jump_key(sel - 1) != _jump_key(sel):
			list_scroll.ensure_control_visible(head)
	_to_head = false
	list_scroll.ensure_control_visible(row_ctrls[sel])


func _fill_prompts() -> void:
	UI.clear(prompts)
	var list := []
	for a in _actions:
		list.append([String(a[0]), String(a[1])])
	if not rows.is_empty() and sel < rows.size() and (rows[sel] as Dictionary).has("adjust"):
		list.append(["◀▶", "Change"])
	elif _can_jump():
		list.append(["◀▶", "Section" if _sectioned() else ("Type" if _grouped() else "Letter")])
	if tabs.size() > 1:
		list.append(["LB RB", "Tab"])
	if not cats.is_empty():
		list.append(["LT RT", "Category"])
	if Game.party.size() > 1 and not host.has_method("pad_no_chars"):
		list.append(["Y" if not cats.is_empty() else "LT RT", "Other character"])
	_rs_shown = _can_scroll_detail()
	if _rs_shown:
		list.append(["RS", "Scroll text"])
	var back := String(host.call("pad_back_text")) if host.has_method("pad_back_text") else ""
	if back != "-":
		list.append(["B", back if back != "" else "Leave"])
	if list.is_empty():
		var na := UI.label(Lang.t("Ikke muligt lige nu"), 15, PadHud.DIM)
		na.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		prompts.add_child(na)
	for e in list:
		var row := UI.hbox(5)
		for k in String(e[0]).split(" "):
			row.add_child(PadHud.glyph(k, 14))
		var l := UI.label(String(e[1]), 15, PadHud.TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		prompts.add_child(row)


## Long, alphabetical lists: left/right jumps to the previous/next initial letter.
func _alpha() -> bool:
	return rows.size() > (8 if _grouped() else 14) and not host.has_method("pad_no_alpha")


func _grouped() -> bool:
	return not rows.is_empty() and (rows[0] as Dictionary).has("group")


func _sectioned() -> bool:
	return not rows.is_empty() and (rows[0] as Dictionary).has("section")


## Is there anywhere for left/right to jump? With sections: only when two of them have rows.
func _can_jump() -> bool:
	return _jump_key(0) != _jump_key(rows.size() - 1) if _sectioned() else _alpha()


## What left/right jumps between: the row's section or group, or else the first letter of its name.
func _jump_key(i: int) -> String:
	var r: Dictionary = rows[i]
	if r.has("section"):
		return str(r["section"])
	return str(r["group"]) if r.has("group") else String(r.get("text", "")).substr(0, 1).to_upper()


func _select(i: int) -> void:
	if rows.is_empty():
		return
	sel = clampi(i, 0, rows.size() - 1)
	_show_sel()


func _set_tab(id: String) -> void:
	if id == tab:
		return
	tab = id
	sel = 0
	refresh()


func step_tab(d: int) -> void:
	if tabs.size() < 2:
		return
	var i := 0
	for k in tabs.size():
		if String(tabs[k][0]) == tab:
			i = k
	_set_tab(String(tabs[posmod(i + d, tabs.size())][0]))


func _jump_letter(d: int) -> void:
	if rows.is_empty():
		return
	var cur := _jump_key(sel)
	var i := sel
	while true:
		i += d
		if i < 0 or i >= rows.size():
			return
		var l := _jump_key(i)
		if l != cur:
			if d < 0:
				# To the first name with that letter (or the first in the group).
				while i > 0 and _jump_key(i - 1) == l:
					i -= 1
			_to_head = _sectioned()
			_select(i)
			return


func _side(d: int) -> void:
	if rows.is_empty():
		return
	var r: Dictionary = rows[sel]
	if r.has("adjust"):
		(r["adjust"] as Callable).call(d)
		refresh()
	elif _can_jump():
		_jump_letter(d)


func _do(key: String) -> bool:
	for a in _actions:
		if String(a[0]) == key:
			var cb: Callable = a[2]
			if cb.is_valid():
				# Deferred until after input handling: the action can change the screen (for example Unload
				# Character), and then this screen must not carry on in the middle of its own _input.
				_run_action.call_deferred(cb)
			return true
	return false


func _run_action(cb: Callable) -> void:
	if not cb.is_valid():
		return
	cb.call()
	if is_instance_valid(self) and is_inside_tree() and not is_queued_for_deletion():
		refresh()
		_refresh_town_party()


## Y when LT/RT change category: the town screen behind the building changes the character.
func _next_char() -> void:
	var town := _town("pad_step_char")
	if town != null:
		town.call("pad_step_char", 1)


## The screen behind the building that has the given function (the town), or null.
func _town(method: String) -> Node:
	var n := get_parent()
	while n != null and not n.has_method(method):
		n = n.get_parent()
	return n


## The party cards under a building belong to the town screen behind it: redraw them after an
## action, so a new level, gold or healing shows at once (not only when the building closes).
func _refresh_town_party() -> void:
	var town := _town("_refresh_pad_party")
	if town != null:
		town.call("_refresh_pad_party")


func _back() -> void:
	if not (host.has_method("pad_back") and bool(host.call("pad_back"))):
		Game.goto("town", {})
	elif is_instance_valid(self) and not is_queued_for_deletion() \
			and is_instance_valid(host) and not host.is_queued_for_deletion():
		refresh()


## Is a dialog from the building open (for example the guild's question)? Then it controls the buttons.
func _dialog_open() -> bool:
	# A window the building has put on top of itself after start (for example Library).
	for ch in host.get_children():
		if ch is Control and ch != self and (ch as Control).visible and not (ch as Control).has_meta("pad_hidden"):
			return true
	for ch in get_tree().root.find_children("*", "Window", true, false):
		if ch != get_tree().root and (ch as Window).visible:
			return true
	return false


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _dialog_open():
		return
	var b := event as InputEventJoypadButton
	if b != null and b.pressed:
		var used := true
		match b.button_index:
			JOY_BUTTON_DPAD_UP:
				_select(sel - 1)
			JOY_BUTTON_DPAD_DOWN:
				_select(sel + 1)
			JOY_BUTTON_DPAD_LEFT:
				_side(-1)
			JOY_BUTTON_DPAD_RIGHT:
				_side(1)
			JOY_BUTTON_LEFT_SHOULDER:
				step_tab(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				step_tab(1)
			JOY_BUTTON_A:
				_do("A")
			JOY_BUTTON_X:
				_do("X")
			JOY_BUTTON_Y:
				if not _do("Y") and not cats.is_empty() and not host.has_method("pad_no_chars"):
					_next_char.call_deferred()
			JOY_BUTTON_RIGHT_STICK:
				_do("R3")
			JOY_BUTTON_B:
				_back.call_deferred()
			_:
				used = false
		# An action may have removed the window from the tree (for example a new screen); then there is no viewport.
		if used and is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	# Left stick: up/down in the list.
	var m := event as InputEventJoypadMotion
	if m != null and m.axis in [JOY_AXIS_LEFT_Y, JOY_AXIS_LEFT_X]:
		get_viewport().set_input_as_handled()


func _load_icons() -> void:
	for n in ICONS_PER_FRAME:
		if _icon_wait.is_empty():
			return
		var best := -1
		for k in _icon_wait:
			if best < 0 or absi(int(k) - sel) < absi(best - sel):
				best = int(k)
		var tr: TextureRect = _icon_wait[best]
		_icon_wait.erase(best)
		if not is_instance_valid(tr) or best >= rows.size():
			continue
		var r: Dictionary = rows[best]
		var t: Texture2D = r.get("icon", null)
		var fn: Callable = r.get("icon_fn", Callable())
		if t == null and fn.is_valid():
			t = fn.call()
		t = PadHud.cut_out(t)
		if t != null:
			_tex_keep.append(t)
			tr.texture = t


var _rs_shown := false


func _can_scroll_detail() -> bool:
	var vb := _detail_vbar()
	return vb != null and vb.max_value > vb.page + 4.0


## The vertical scroll bar of whatever is shown on the right: the text, or the first
## ScrollContainer inside a custom detail control (e.g. the item card in shops).
func _detail_vbar() -> VScrollBar:
	if page_panel.visible:
		return page_scroll.get_v_scroll_bar()
	if detail.visible:
		return detail.get_v_scroll_bar()
	if detail_box.visible:
		var sc := _find_scroll(detail_box)
		if sc != null:
			return sc.get_v_scroll_bar()
	return null


static func _find_scroll(n: Node) -> ScrollContainer:
	for c in n.get_children():
		if c is ScrollContainer:
			return c
		var f := _find_scroll(c)
		if f != null:
			return f
	return null


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_load_icons()
	# The detail card is laid out after _show_sel, so show/hide the RS hint once it is known.
	if _can_scroll_detail() != _rs_shown:
		_fill_prompts()
	# The right stick scrolls the text on the right (long explanations, the manual).
	var ry := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(ry) > 0.25 and not _dialog_open():
		var vb := _detail_vbar()
		if vb != null:
			vb.value += ry * 900.0 * delta
	var y := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	var x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var d := 0
	if y < -0.6:
		d = -1
	elif y > 0.6:
		d = 1
	elif x < -0.6:
		d = -2
	elif x > 0.6:
		d = 2
	if d == 0:
		_held_dir = 0
		return
	if d == _held_dir:
		_repeat -= delta
		if _repeat > 0.0:
			return
		_repeat = 0.09
	else:
		_held_dir = d
		_repeat = 0.35
	if _dialog_open():
		return
	if absi(d) == 1:
		_select(sel + d)
	else:
		_side(signi(d))


## Details about an item as in the character sheet's Info (light card, so the table can be read).
static func item_card(id: String, known: bool = true, idl: int = -1, head: String = "") -> Control:
	var v := UI.vbox(8)
	if head != "":
		var hl := RichTextLabel.new()
		hl.bbcode_enabled = true
		hl.fit_content = true
		hl.add_theme_color_override("default_color", PadHud.TEXT)
		hl.add_theme_font_size_override("normal_font_size", 17)
		hl.text = head
		v.add_child(hl)
	if not DB.ITEMS.has(id):
		return v
	var s := Sheets.new()
	s.char_box = UI.vbox(2)
	s.info_known = known
	s.info_idl = idl
	s.call("_tab_item", id)
	var box: Control = s.char_box
	s.free()
	var p := UI.panel()
	var m := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(side, 10)
	m.add_child(box)
	p.add_child(m)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(p)
	v.add_child(sc)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return v

class_name PadHud
extends RefCounted
## Shared parts for the controller layout (the dungeon and town): controller buttons, frames, the party's cards
## and the button list. The pictures are in own_art/ui/pad (made with ChatGPT); if they are missing,
## everything is drawn with code.

const TEXT := Color(0.95, 0.9, 0.8)
const DIM := Color(0.8, 0.72, 0.57)


## Our own pictures for the controller layout (own_art/ui/pad, made with ChatGPT). If they are missing,
## buttons and frames are drawn with code instead.
static func tex(n: String) -> Texture2D:
	var p := "res://own_art/ui/pad/" + n + ".png"
	return load(p) if ResourceLoader.exists(p) else null


## 9-patch of a frame (m = the corners' size, c = content margin l, t, r, b).
static func box(n: String, m: int, c: Array) -> StyleBoxTexture:
	var tex := tex(n)
	if tex == null:
		return null
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.set_texture_margin_all(m)
	s.content_margin_left = c[0]
	s.content_margin_top = c[1]
	s.content_margin_right = c[2]
	s.content_margin_bottom = c[3]
	return s

## Like box, but with its own edge sizes horizontally (lr) and vertically (tb), for example for long plates.
static func box2(n: String, lr: int, tb: int, c: Array) -> StyleBoxTexture:
	var s := box(n, 0, c)
	if s == null:
		return null
	s.texture_margin_left = lr
	s.texture_margin_right = lr
	s.texture_margin_top = tb
	s.texture_margin_bottom = tb
	return s


## Dark, rounded box on top of the 3D picture.
static func chip() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := box("frame_chip", 14, [14, 7, 16, 7])
	if tb != null:
		tb.modulate_color = Color(1, 1, 1, 0.9)
		p.add_theme_stylebox_override("panel", tb)
		return p
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.02, 0.82)
	sb.border_color = Color(0.42, 0.31, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Buttons with their own picture (own_art/ui/pad/btn_<name>.png, the letters are painted in).
const BTN := {"A": "btn_a", "B": "btn_b", "X": "btn_x", "Y": "btn_y", "LB": "btn_lb", "RB": "btn_rb",
	"LT": "btn_lt", "RT": "btn_rt", "LS": "btn_ls", "RS": "btn_rs", "L3": "btn_l3", "R3": "btn_r3",
	"VIEW": "btn_view", "MENU": "btn_menu", "SHARE": "btn_share", "HOME": "btn_home", "DPAD": "btn_dpad",
	"◀▶": "btn_dpad_lr", "▲▼": "btn_dpad_ud", "▲": "btn_dpad_up", "▼": "btn_dpad_down",
	"◀": "btn_dpad_left", "▶": "btn_dpad_right"}

## Controller button as a small mark. If the button has its own picture, it is used; otherwise a gem
## or iron plate with the letters on top (A green, B red, X blue, Y yellow, the rest grey).
static func glyph(key: String, size: int = 15) -> Control:
	var bt := tex(BTN[key]) if BTN.has(key) else null
	if bt != null:
		var br := TextureRect.new()
		br.texture = bt
		br.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		br.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		# The pictures are cropped tight; 0.85 gives the same visible size as the old gems.
		var bh := roundf((size + 12) * 0.85)
		br.custom_minimum_size = Vector2(roundf(bh * bt.get_width() / float(bt.get_height())), bh)
		br.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		br.mouse_filter = Control.MOUSE_FILTER_IGNORE
		br.tooltip_text = key
		return br
	var gems := {"A": "gem_green", "B": "gem_red", "X": "gem_blue", "Y": "gem_yellow"}
	var tex_name := String(gems.get(key, "gem_grey" if key.length() <= 2 and not key in ["LB", "RB", "LT", "RT"] else "plate_wide"))
	var tex := tex(tex_name)
	if tex != null:
		var wide := tex_name == "plate_wide"
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		var h := size + 12
		tr.custom_minimum_size = Vector2(maxf(h * 1.9, key.length() * size * 0.75 + 16) if wide else h, h)
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := UI.label(key, size if key.length() == 1 else size - 3, Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 4)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tr.add_child(l)
		return tr
	var cols := {"A": Color(0.25, 0.61, 0.25), "B": Color(0.72, 0.22, 0.18), "X": Color(0.18, 0.44, 0.75),
		"Y": Color(0.79, 0.63, 0.13)}
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = cols.get(key, Color(0.23, 0.23, 0.23))
	sb.set_corner_radius_all(20)
	sb.content_margin_left = 7 if key.length() > 1 else 4
	sb.content_margin_right = sb.content_margin_left
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size + 10, size + 10)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(key, size if key.length() == 1 else size - 4, Color(0.1, 0.07, 0.02) if key == "Y" else Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p

## Keyboard key as a small mark (the immersive dungeon with mouse and keyboard): dark key with a light edge.
static func key_glyph(key: String, size: int = 15) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.07, 0.04, 0.92)
	sb.border_color = Color(0.72, 0.58, 0.34)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size + 10, size + 10)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(key, size if key.length() <= 2 else size - 3, Color(1.0, 0.9, 0.68))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	p.add_child(l)
	return p


## The button list with keyboard keys: each line can also be clicked with the mouse ([key, text, Callable]).
static func fill_key_prompts(box: VBoxContainer, list: Array) -> void:
	UI.clear(box)
	for e in list:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		var hov := StyleBoxFlat.new()
		hov.bg_color = Color(0.3, 0.2, 0.08, 0.55)
		hov.set_corner_radius_all(6)
		for st in ["normal", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", hov)
		var row := UI.hbox(6)
		row.alignment = BoxContainer.ALIGNMENT_END
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := UI.label(String(e[1]), 15, TEXT)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 5)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
		for k in String(e[0]).split(" "):
			row.add_child(key_glyph(k, 14))
		b.add_child(row)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.custom_minimum_size = Vector2(0, 28)
		row.minimum_size_changed.connect(func(): b.custom_minimum_size.x = row.get_combined_minimum_size().x + 8)
		b.custom_minimum_size.x = row.get_combined_minimum_size().x + 8
		if e.size() > 2 and (e[2] as Callable).is_valid():
			b.pressed.connect(e[2])
		box.add_child(b)


## The strip's end as a clickable button with a key (the immersive dungeon): for example "◀ Previous" (Shift+N).
static func side_button(key: String, text: String, cb: Callable) -> Control:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "pressed", "focus", "hover"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var v := UI.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := key_glyph(key, 13)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(g)
	var l := UI.label(text, 12, DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	b.custom_minimum_size = v.get_combined_minimum_size()
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_entered.connect(func(): l.add_theme_color_override("font_color", TEXT))
	b.mouse_exited.connect(func(): l.add_theme_color_override("font_color", DIM))
	b.pressed.connect(cb)
	return b


static func side(key: String, text: String) -> Control:
	var v := UI.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var g := glyph(key, 13)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(g)
	var l := UI.label(text, 12, DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return v

## A card in the party strip: portrait, name, race and guild, life and magic bar and a line
## (the order in combat, otherwise hit points). on_pick is called on click.
static func card(c: Dictionary, sel: bool, line: String, line_col: Color, on_pick: Callable) -> Control:
	var card := PanelContainer.new()
	var tb := box("frame_card_selected" if sel else "frame_card", 26, [12, 7, 12, 14])
	if tb != null:
		# The frame is transparent inside; a warm leather base is drawn under it.
		var bgt := tex("card_bg_selected" if sel else "card_bg")
		if bgt != null:
			var cb := CardBox.new()
			cb.frame = tb
			cb.bg = bgt
			cb.content_margin_left = tb.content_margin_left
			cb.content_margin_top = tb.content_margin_top
			cb.content_margin_right = tb.content_margin_right
			cb.content_margin_bottom = tb.content_margin_bottom
			card.add_theme_stylebox_override("panel", cb)
		else:
			card.add_theme_stylebox_override("panel", tb)
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.11, 0.06) if sel else Color(0.09, 0.06, 0.04)
		sb.border_color = Color(1.0, 0.83, 0.42) if sel else Color(0.35, 0.25, 0.15)
		sb.set_border_width_all(3 if sel else 1)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", sb)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	card.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			on_pick.call())
	var row := UI.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var pic := TextureRect.new()
	pic.texture = MordorPics.portrait(MordorPics.portrait_of(c))
	pic.custom_minimum_size = Vector2(84, 84)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not c["alive"]:
		pic.modulate = Color(0.4, 0.4, 0.4)
	row.add_child(pic)
	var col := UI.vbox(1)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var top := UI.hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var nm := UI.label(String(c["name"]), 16, UI.SKIN_TITLE)
	nm.clip_text = true
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var lv := level_state(c)
	if String(lv[0]) != "":
		var tg := UI.label(String(lv[0]), 12, lv[2])
		tg.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		tg.add_theme_constant_override("outline_size", 4)
		tg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tg)
	# Second line: race/guild/level, a status (for example Poisoned) or the combat order. Only one line,
	# so the card can hold the bars without hitting the gold edge.
	var st := Game.status_text(c)
	var sub_t := st if st != "OK" else "%s %s %d" % [DB.RACES[c["race"]]["name"], DB.GUILDS[c["guild"]]["name"], int(c["level"])]
	var sub_c: Color = Color(1.0, 0.5, 0.4) if st != "OK" else DIM
	if line != "" and line != hp_line(c) and st == "OK":
		sub_t = line
		sub_c = line_col
	var sl := UI.label(sub_t, 12, sub_c)
	sl.clip_text = true
	col.add_child(sl)
	col.add_child(bar(float(c["hp"]) / maxf(1.0, float(c["max_hp"])), Color(0.78, 0.25, 0.17),
		Lang.t("Liv %d / %d") % [int(c["hp"]), int(c["max_hp"])]))
	var mmax := Game.max_mp_total(c)
	if mmax > 0:
		col.add_child(bar(float(c["mp"]) / float(mmax), Color(0.24, 0.48, 0.84),
			Lang.t("Mana %d / %d") % [int(c["mp"]), mmax]))
	if c["alive"]:
		col.add_child(xp_bar(float(lv[1]), lv[2]))
	return card


## [mark, share toward the next level, colour]: gold percent, green "Can level", purple "Pinned".
static func level_state(c: Dictionary) -> Array:
	if not c.get("alive", true):
		return ["", 0.0, DIM]
	if Game.is_pinned(c):
		return [Lang.t("Låst fast"), 1.0, Color(0.85, 0.5, 1.0)]
	if Game.can_train(c):
		return [Lang.t("Kan stige"), 1.0, Color(0.45, 0.95, 0.4)]
	var l := int(c["level"])
	var lo := Game.xp_for(c, l - 1) if l > 1 else 0
	var hi := Game.xp_for(c, l)
	var f := clampf(float(int(c["xp"]) - lo) / float(maxi(1, hi - lo)), 0.0, 0.99)
	return ["%d%%" % int(floor(f * 100.0)), f, Color(0.95, 0.78, 0.35)]


## The experience bar below HP/MP: ChatGPT's green bar in the same frame, a little lower.
## Pinned is coloured purple. Without the pictures a thin, drawn line.
static func xp_bar(frac: float, col: Color) -> Control:
	var pb := PadBar.make("purple" if col.b > col.g else "green", frac, true)   # pinned: purple
	if pb != null:
		return pb
	if tex("bar_fill_green") != null and tex("bar_frame") != null:
		var b := _bar(maxf(frac, 0.0), col, "bar_fill_green")
		b.custom_minimum_size.y = 11
		if col.b > col.g:
			b.get_child(1).modulate = Color(1.3, 0.55, 1.6)   # the fill (the groove comes first)
		return b
	return _xp_line(frac, col)


static func _xp_line(frac: float, col: Color) -> Control:
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.04, 0.02, 0.85)
	bg.custom_minimum_size.y = 5
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fg := ColorRect.new()
	fg.color = col
	fg.anchor_top = 0.0
	fg.anchor_bottom = 1.0
	fg.anchor_right = clampf(frac, 0.0, 1.0)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fg)
	return bg


static func bar(frac: float, col: Color, text: String = "") -> Control:
	# ChatGPT's brass/leather bars (card_bar_*), otherwise the older ones (bar_frame + bar_fill_*).
	var b: Control = PadBar.make("red" if col.r > col.b else "blue", frac)
	if b == null:
		b = _bar(frac, col)
	if text == "":
		return b
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 18)
	var l := UI.label(text, 11, Color(1, 0.97, 0.9))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.03, 0.0, 0.9))
	l.add_theme_constant_override("outline_size", 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_top = -1
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_child(l)
	return b


static func _bar(frac: float, col: Color, fill: String = "") -> Control:
	# Our own pictures (bar_frame + bar_fill_red/blue/green), when they exist.
	var fill_name := fill if fill != "" else ("bar_fill_red" if col.r > col.b else "bar_fill_blue")
	var frame_t := tex("bar_frame")
	var fill_t := tex(fill_name)
	if frame_t != null and fill_t != null:
		var holder := Control.new()
		holder.custom_minimum_size.y = 14
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var clip := Control.new()
		clip.clip_contents = true
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.anchor_left = 0.015
		clip.anchor_right = 0.015 + 0.97 * clampf(frac, 0.0, 1.0)
		clip.anchor_top = 0.2
		clip.anchor_bottom = 0.8
		holder.add_child(clip)
		var ft := TextureRect.new()
		ft.texture = fill_t
		ft.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ft.stretch_mode = TextureRect.STRETCH_SCALE
		ft.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ft.anchor_bottom = 1.0
		# The fill is stretched over the groove's whole width and cut off, so the ends are not squeezed.
		ft.anchor_right = 1.0 / maxf(0.02, clampf(frac, 0.0, 1.0))
		clip.add_child(ft)
		var fr := NinePatchRect.new()
		fr.texture = frame_t
		fr.patch_margin_left = 24
		fr.patch_margin_right = 24
		fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(fr)
		holder.move_child(fr, 0)   # the groove behind, the fill on top
		return holder
	var bg := ColorRect.new()
	bg.color = col.darkened(0.7)
	bg.custom_minimum_size.y = 8
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fg := ColorRect.new()
	fg.color = col
	fg.anchor_bottom = 1.0
	fg.anchor_right = clampf(frac, 0.0, 1.0)
	fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(fg)
	return bg


## Button list (right-aligned): [["A", "Fight"], ["LB RB", "Side step"], ...].
static func fill_prompts(box: VBoxContainer, list: Array) -> void:
	UI.clear(box)
	for e in list:
		var row := UI.hbox(6)
		row.alignment = BoxContainer.ALIGNMENT_END
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := UI.label(String(e[1]), 15, TEXT)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 5)
		row.add_child(l)
		for k in String(e[0]).split(" "):
			row.add_child(glyph(k, 16))
		box.add_child(row)


## The party strip at the bottom (share of the screen's height). The cards are put in the returned HBox.
## prev_cb/next_cb: the immersive dungeon with mouse and keyboard; the ends become clickable buttons with keys.
static func strip(parent: Control, frac: float, prev_cb: Callable = Callable(), next_cb: Callable = Callable()) -> HBoxContainer:
	var s := PanelContainer.new()
	var st := tex("strip_bg")
	var holder: Control = s
	if st != null:
		# Our own picture (wood and stone) stretched over the whole width, with iron clasps at the ends.
		var tb := StyleBoxTexture.new()
		tb.texture = st
		s.add_theme_stylebox_override("panel", tb)
		var endt := tex("strip_end")
		if endt != null:
			var ends := HBoxContainer.new()
			ends.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s.add_child(ends)
			for k in 2:
				var e := TextureRect.new()
				e.texture = endt
				e.flip_h = k == 1
				e.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
				e.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
				e.mouse_filter = Control.MOUSE_FILTER_IGNORE
				ends.add_child(e)
				if k == 0:
					var gap := Control.new()
					gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
					ends.add_child(gap)
		var m := MarginContainer.new()
		for side_n in ["margin_left", "margin_right"]:
			m.add_theme_constant_override(side_n, 34)
		m.add_theme_constant_override("margin_top", 12)
		m.add_theme_constant_override("margin_bottom", 8)
		s.add_child(m)
		holder = m
	else:
		var ss := StyleBoxFlat.new()
		ss.bg_color = Color(0.03, 0.02, 0.016, 0.96)
		ss.border_color = Color(0.42, 0.31, 0.16)
		ss.border_width_top = 2
		ss.set_content_margin_all(10)
		s.add_theme_stylebox_override("panel", ss)
	s.anchor_top = 1.0 - frac
	s.anchor_right = 1.0
	s.anchor_bottom = 1.0
	parent.add_child(s)
	# Air between the cards and the iron clasps at the ends, so four cards do not cover the clasps.
	var srow := UI.hbox(58 if holder is MarginContainer else 10)
	holder.add_child(srow)
	var kb := prev_cb.is_valid()
	srow.add_child(side_button("⇧N", "Prev", prev_cb) if kb else side("LT", "Prev"))
	var cards := UI.hbox(8)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srow.add_child(cards)
	srow.add_child(side_button("N", "Next", next_cb) if kb else side("RT", "Next"))
	return cards


## Fewer than four in the party: the cards get the same width as with four and stand in the middle.
static func center_cards(cards: HBoxContainer) -> void:
	var n := cards.get_child_count()
	if n == 0 or n >= 4:
		return
	for k in 2:
		var f := Control.new()
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.size_flags_stretch_ratio = (4 - n) / 2.0
		if k == 0:
			cards.add_child(f)
			cards.move_child(f, 0)
		else:
			cards.add_child(f)


## The card's line outside combat: hit points and magic.
static func hp_line(c: Dictionary) -> String:
	var mmax := Game.max_mp_total(c)
	return Lang.t("Liv %d/%d") % [c["hp"], c["max_hp"]] + (Lang.t(" · mana %d/%d") % [c["mp"], mmax] if mmax > 0 else "")


static var _cut_cache := {}

## List icon without black background: dark pixels connected to the edge are made
## transparent (the monster pictures have a black base). Small copies are cached.
static func cut_out(t: Texture2D, px: int = 48) -> Texture2D:
	if t == null:
		return null
	var key := t.resource_path if t.resource_path != "" else str(t.get_instance_id())
	if _cut_cache.has(key):
		return _cut_cache[key]
	var img := t.get_image()
	if img == null:
		return t
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var sc := float(px) / float(maxi(img.get_width(), img.get_height()))
	if sc < 1.0:
		img.resize(maxi(1, roundi(img.get_width() * sc)), maxi(1, roundi(img.get_height() * sc)), Image.INTERPOLATE_BILINEAR)
	var w := img.get_width()
	var h := img.get_height()
	var seen := PackedByteArray()
	seen.resize(w * h)
	var st: Array[int] = []
	for x in w:
		st.append(x)
		st.append((h - 1) * w + x)
	for y in h:
		st.append(y * w)
		st.append(y * w + w - 1)
	while not st.is_empty():
		var i: int = st.pop_back()
		if seen[i] != 0:
			continue
		var x := i % w
		var y := i / w
		var c := img.get_pixel(x, y)
		if c.a > 0.1 and maxf(c.r, maxf(c.g, c.b)) > 0.09:
			continue
		seen[i] = 1
		img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
		if x > 0: st.append(i - 1)
		if x < w - 1: st.append(i + 1)
		if y > 0: st.append(i - w)
		if y < h - 1: st.append(i + w)
	# Soft edge: dark pixels right next to the removed ones become semi-transparent.
	for y in h:
		for x in w:
			var i := y * w + x
			if seen[i] != 0:
				continue
			var near := (x > 0 and seen[i - 1] != 0) or (x < w - 1 and seen[i + 1] != 0) \
				or (y > 0 and seen[i - w] != 0) or (y < h - 1 and seen[i + w] != 0)
			if near:
				var c := img.get_pixel(x, y)
				if maxf(c.r, maxf(c.g, c.b)) < 0.2:
					img.set_pixel(x, y, Color(c.r, c.g, c.b, c.a * 0.5))
	var out := ImageTexture.create_from_image(img)
	_cut_cache[key] = out
	return out


## The card's style: leather base (a little inside) with the gold frame on top.
class CardBox extends StyleBox:
	var frame: StyleBox
	var bg: Texture2D

	func _draw(ci: RID, rect: Rect2) -> void:
		RenderingServer.canvas_item_add_texture_rect(ci, rect.grow(-7.0), bg.get_rid())
		frame.draw(ci, rect)


## Controller: small Yes/No and message windows (AcceptDialog/ConfirmationDialog) in the same style as
## the rest of the controller layout: dark frame without title bar and close cross, the title in gold and
## the buttons with A/B marks. If the window only has text, A always means OK and B always Cancel.
static func style_dialog(d: AcceptDialog) -> void:
	if d == null or d.has_meta("pad_styled"):
		return
	d.set_meta("pad_styled", true)
	var custom := false
	for ch in d.get_children():
		if ch is Control:
			custom = true
	var title := String(d.title)
	d.borderless = true
	var pb := box("panel_dark", 40, [30, 24, 30, 22])
	if pb != null:
		d.add_theme_stylebox_override("panel", pb)
	var lbl := d.get_label()
	lbl.add_theme_color_override("font_color", TEXT)
	lbl.add_theme_font_size_override("font_size", 17)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if title != "" and not custom:
		# The title in gold above the text (a Label cannot mix colours, so two labels in a box).
		var v := UI.vbox(8)
		var tl := UI.label(title.capitalize() if title == title.to_upper() else title, 19, Color(1.0, 0.83, 0.42))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(tl)
		var body := UI.label(d.dialog_text, 17, TEXT)
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.autowrap_mode = lbl.autowrap_mode
		if lbl.autowrap_mode != TextServer.AUTOWRAP_OFF:
			body.custom_minimum_size.x = 420
		v.add_child(body)
		lbl.visible = false
		d.add_child(v)
		custom = false
	var buttons: Array = [[d.get_ok_button(), "A"]]
	if d is ConfirmationDialog:
		buttons.append([(d as ConfirmationDialog).get_cancel_button(), "B"])
	var hb := d.get_ok_button().get_parent()
	for b in hb.get_children():
		if b is Button and b != d.get_ok_button() and not (d is ConfirmationDialog and b == (d as ConfirmationDialog).get_cancel_button()):
			buttons.append([b, "B"])
	var plate := box2("tab_plate", 18, 10, [46, 6, 18, 6])
	for e in buttons:
		var b: Button = e[0]
		if plate != null:
			for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
				b.add_theme_stylebox_override(st, plate)
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(cn, TEXT)
		b.add_theme_font_size_override("font_size", 16)
		b.custom_minimum_size = Vector2(120, 40)
		var g := glyph(String(e[1]), 11)
		var gh := g.custom_minimum_size.y
		g.anchor_top = 0.5
		g.anchor_bottom = 0.5
		g.offset_left = 16
		g.offset_right = 16 + gh
		g.offset_top = -gh / 2.0
		g.offset_bottom = gh / 2.0
		g.set_meta("pad_glyph", true)
		b.add_child(g)
		if not custom:
			b.focus_mode = Control.FOCUS_NONE
	if not custom:
		d.set_meta("pad_simple", true)
	PadDialogShade.attach(d)

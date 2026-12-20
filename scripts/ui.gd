class_name UI
extends RefCounted
## Små hjælpere til at bygge brugerfladen i kode – i Windows 3.1-stil som originalen.

const TEXT := Color(0, 0, 0)
const GOLD := Color(0.0, 0.0, 0.5)        # overskrifter (mørkeblå som i originalen)
const DIM := Color(0.27, 0.27, 0.27)
const BAD := Color(0.7, 0.0, 0.0)
const GOOD := Color(0.0, 0.45, 0.0)
const MANA := Color(0.0, 0.0, 0.65)
const FACE := Color(0.75, 0.75, 0.75)     # grå vinduesflade
const TITLE := Color(0.0, 0.0, 0.5)       # titelbjælke
const LIGHT := Color(1, 1, 1)
const SHADOW := Color(0.5, 0.5, 0.5)
const INFO_BG := Color(1.0, 1.0, 0.88)    # den lysegule baggrund i Party Information


## Den gule markering for controlleren. Gennemsigtig, når man bruger mus (Pad.set_active).
static var focus_box: StyleBoxFlat
## Fantasy-skin (own_art/ui): pergament, træ og guld i stedet for det grå Windows-look.
static var skinned := false
## Skærmen bygges med controller-layoutet (sættes af main.gd ud fra Display.use_pad_ui()).
static var pad_ui := false
const SKIN := "res://own_art/ui/skin/"
const SKIN_TITLE := Color(1.0, 0.9, 0.68)
const SKIN_TEXT := Color(0.22, 0.12, 0.05)    # mørkebrun knaptekst
const SKIN_RED := Color(0.5, 0.1, 0.06)       # dæmpet mørkerød


static func skin_tex(n: String) -> Texture2D:
	var p := SKIN + n + ".png"
	return load(p) if ResourceLoader.exists(p) else null


## 9-patch fra skin-mappen. m = ikke-strækbare kanter (v, t, h, b), c = indholdsmargen.
static func skin_box(n: String, m: Array, c: Array) -> StyleBoxTexture:
	var tex := skin_tex(n)
	if tex == null:
		return null
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = m[0]
	s.texture_margin_top = m[1]
	s.texture_margin_right = m[2]
	s.texture_margin_bottom = m[3]
	s.content_margin_left = c[0]
	s.content_margin_top = c[1]
	s.content_margin_right = c[2]
	s.content_margin_bottom = c[3]
	return s


## Skin-udgaven (fx "field" eller "panel"), når fantasy-brugerfladen er slået til, ellers sb.
static func skinned_or(n: String, sb: StyleBox) -> StyleBox:
	if not skinned:
		return sb
	var m := 8 if n == "field" else 12
	var c := int(sb.content_margin_left) if sb.content_margin_left >= 0 else 4
	var s := skin_box(n, [m, m, m, m], [maxi(c, 5), maxi(c, 4), maxi(c, 5), maxi(c, 4)])
	return s if s != null else sb


static func _rot(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.rotate_90(CLOCKWISE)
	return ImageTexture.create_from_image(img)


static func make_theme() -> Theme:
	var t := Theme.new()
	focus_box = StyleBoxFlat.new()
	focus_box.draw_center = false
	focus_box.set_border_width_all(3)
	focus_box.border_color = Color(1.0, 0.85, 0.1, 0.0)
	focus_box.set_expand_margin_all(2)
	t.default_font_size = 16

	var panel := _bevel(FACE, false)
	panel.set_content_margin_all(6)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	var bn := _bevel(FACE, false)
	var bp := _bevel(Color(0.68, 0.68, 0.68), true)
	var bd := _bevel(FACE, false)
	for s in [bn, bp, bd]:
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 3
		s.content_margin_bottom = 3
	t.set_stylebox("normal", "Button", bn)
	t.set_stylebox("hover", "Button", bn)
	t.set_stylebox("pressed", "Button", bp)
	t.set_stylebox("disabled", "Button", bd)
	for cls in ["Button", "OptionButton", "CheckBox", "ItemList", "TextureButton", "HSlider"]:
		t.set_stylebox("focus", cls, focus_box)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", TEXT)
	t.set_color("font_focus_color", "Button", TEXT)
	t.set_color("font_hover_pressed_color", "Button", TEXT)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.5, 0.5))
	t.set_color("font_color", "Label", TEXT)

	var le := StyleBoxFlat.new()
	le.bg_color = Color.WHITE
	le.border_color = SHADOW
	le.set_border_width_all(2)
	le.set_content_margin_all(4)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.5, 0.5))
	t.set_color("selection_color", "LineEdit", Color(0.6, 0.7, 1.0))
	t.set_color("default_color", "RichTextLabel", TEXT)

	# Dialogbokse (Ja/Nej osv.) som originalens: blå titellinje, grå flade og sort tekst.
	var wb := StyleBoxFlat.new()
	wb.bg_color = TITLE
	wb.border_color = SHADOW
	wb.set_border_width_all(1)
	wb.expand_margin_left = 3
	wb.expand_margin_right = 3
	wb.expand_margin_bottom = 3
	wb.expand_margin_top = 28
	t.set_stylebox("embedded_border", "Window", wb)
	t.set_stylebox("embedded_unfocused_border", "Window", wb)
	t.set_constant("title_height", "Window", 26)
	t.set_color("title_color", "Window", Color.WHITE)
	t.set_font_size("title_font_size", "Window", 16)
	var dp := StyleBoxFlat.new()
	dp.bg_color = FACE
	dp.set_content_margin_all(10)
	t.set_stylebox("panel", "AcceptDialog", dp)
	t.set_stylebox("panel", "ConfirmationDialog", dp)

	# Rullelister, valglister og afkrydsningsfelter i samme grå stil (ellers er de mørke).
	var sunk := StyleBoxFlat.new()
	sunk.bg_color = Color.WHITE
	sunk.border_color = SHADOW
	sunk.set_border_width_all(2)
	sunk.set_content_margin_all(3)
	var sel := StyleBoxFlat.new()
	sel.bg_color = TITLE
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(0.85, 0.88, 1.0)
	t.set_stylebox("panel", "ItemList", sunk)
	t.set_stylebox("focus", "ItemList", focus_box)
	t.set_stylebox("selected", "ItemList", sel)
	t.set_stylebox("selected_focus", "ItemList", sel)
	t.set_stylebox("hovered", "ItemList", hov)
	# Uden disse bruger Godot sit mørke standardtema, når musen holdes over den valgte linje.
	t.set_stylebox("hovered_selected", "ItemList", sel)
	t.set_stylebox("hovered_selected_focus", "ItemList", sel)
	t.set_stylebox("cursor", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("cursor_unfocused", "ItemList", StyleBoxEmpty.new())
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_hovered_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("font_hovered_selected_color", "ItemList", Color.WHITE)
	t.set_font_size("font_size", "ItemList", 14)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var ob := _bevel(FACE, st == "pressed")
		ob.content_margin_left = 8
		ob.content_margin_right = 22
		ob.content_margin_top = 3
		ob.content_margin_bottom = 3
		t.set_stylebox(st, "OptionButton", ob)
	t.set_stylebox("focus", "OptionButton", focus_box)
	for col in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color",
			"font_hover_pressed_color"]:
		t.set_color(col, "OptionButton", TEXT)
		t.set_color(col, "CheckBox", TEXT)
	t.set_color("font_disabled_color", "OptionButton", Color(0.5, 0.5, 0.5))
	t.set_stylebox("focus", "CheckBox", focus_box)
	var pm := _bevel(FACE, false)
	pm.set_content_margin_all(4)
	t.set_stylebox("panel", "PopupMenu", pm)
	t.set_stylebox("hover", "PopupMenu", sel)
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_color", "TooltipLabel", TEXT)
	var tip := StyleBoxFlat.new()
	tip.bg_color = INFO_BG
	tip.border_color = SHADOW
	tip.set_border_width_all(1)
	tip.set_content_margin_all(4)
	t.set_stylebox("panel", "TooltipPanel", tip)
	Display.load_settings()
	skinned = Display.fantasy_ui and skin_tex("window") != null
	if skinned:
		_apply_skin(t)
	return t


static func _apply_skin(t: Theme) -> void:
	var pn := skin_box("panel", [12, 12, 12, 12], [8, 8, 8, 8])
	t.set_stylebox("panel", "PanelContainer", pn)
	t.set_stylebox("panel", "Panel", pn)
	var bm := [12, 12, 12, 12]
	var bc := [12, 5, 12, 5]
	t.set_stylebox("normal", "Button", skin_box("button", bm, bc))
	t.set_stylebox("hover", "Button", skin_box("button_hover", bm, bc))
	t.set_stylebox("pressed", "Button", skin_box("button_pressed", bm, [12, 6, 12, 4]))
	t.set_stylebox("hover_pressed", "Button", skin_box("button_pressed", bm, [12, 6, 12, 4]))
	t.set_stylebox("disabled", "Button", skin_box("button_disabled", bm, bc))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.42, 0.38))
	for cls in ["Button", "OptionButton"]:
		for cn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(cn, cls, SKIN_TEXT)
	var oc := [12, 5, 26, 5]
	t.set_stylebox("normal", "OptionButton", skin_box("button", bm, oc))
	t.set_stylebox("hover", "OptionButton", skin_box("button_hover", bm, oc))
	t.set_stylebox("pressed", "OptionButton", skin_box("button_pressed", bm, oc))
	t.set_stylebox("disabled", "OptionButton", skin_box("button_disabled", bm, oc))
	var fd := skin_box("field", [8, 8, 8, 8], [6, 4, 6, 4])
	t.set_stylebox("normal", "LineEdit", fd)
	t.set_stylebox("focus", "LineEdit", fd)
	t.set_stylebox("read_only", "LineEdit", fd)
	t.set_stylebox("normal", "TextEdit", fd)
	t.set_stylebox("panel", "ItemList", skin_box("field", [8, 8, 8, 8], [5, 5, 5, 5]))
	var pm := skin_box("panel", [12, 12, 12, 12], [6, 6, 6, 6])
	t.set_stylebox("panel", "PopupMenu", pm)
	t.set_stylebox("panel", "TooltipPanel", skin_box("panel", [12, 12, 12, 12], [8, 6, 8, 6]))
	# Dialogbokse: mørk titelbjælke rundt om, pergamentvindue indeni.
	var wb := skin_box("titlebar", [12, 4, 12, 4], [0, 0, 0, 0])
	wb.expand_margin_left = 3
	wb.expand_margin_right = 3
	wb.expand_margin_bottom = 3
	wb.expand_margin_top = 28
	t.set_stylebox("embedded_border", "Window", wb)
	t.set_stylebox("embedded_unfocused_border", "Window", wb)
	t.set_color("title_color", "Window", SKIN_TITLE)
	var dp := skin_box("window", [24, 24, 24, 24], [16, 14, 16, 14])
	t.set_stylebox("panel", "AcceptDialog", dp)
	t.set_stylebox("panel", "ConfirmationDialog", dp)
	# Afkrydsningsfelter og radioknapper.
	for cls in ["CheckBox", "CheckButton"]:
		var on := skin_tex("check_on")
		var off := skin_tex("check_off")
		for n in ["checked", "checked_disabled"]:
			t.set_icon(n, cls, on)
		for n in ["unchecked", "unchecked_disabled"]:
			t.set_icon(n, cls, off)
		t.set_icon("radio_checked", cls, skin_tex("radio_on"))
		t.set_icon("radio_checked_disabled", cls, skin_tex("radio_on"))
		t.set_icon("radio_unchecked", cls, skin_tex("radio_off"))
		t.set_icon("radio_unchecked_disabled", cls, skin_tex("radio_off"))
	# Afkrydsningsfelter uden knapramme (ellers arver de knappens træramme).
	var ce := StyleBoxEmpty.new()
	ce.content_margin_left = 2
	ce.content_margin_top = 2
	ce.content_margin_bottom = 2
	for n in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		t.set_stylebox(n, "CheckBox", ce)
	# Rullebjælker (den vandrette er den lodrette drejet).
	# Indholdsmargenen giver bjælken dens bredde (en StyleBoxTexture har ellers ingen).
	var vs := skin_box("scrollbar", [0, 8, 0, 8], [7, 8, 7, 8])
	var vg := skin_box("scroll_grabber", [0, 8, 0, 8], [7, 12, 7, 12])
	t.set_stylebox("scroll", "VScrollBar", vs)
	t.set_stylebox("scroll_focus", "VScrollBar", vs)
	for n in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(n, "VScrollBar", vg)
	var hs := StyleBoxTexture.new()
	hs.texture = _rot(vs.texture)
	hs.texture_margin_left = 8
	hs.texture_margin_right = 8
	hs.content_margin_top = 7
	hs.content_margin_bottom = 7
	hs.content_margin_left = 8
	hs.content_margin_right = 8
	var hg := StyleBoxTexture.new()
	hg.texture = _rot(vg.texture)
	hg.texture_margin_left = 8
	hg.texture_margin_right = 8
	hg.content_margin_top = 7
	hg.content_margin_bottom = 7
	hg.content_margin_left = 12
	hg.content_margin_right = 12
	t.set_stylebox("scroll", "HScrollBar", hs)
	t.set_stylebox("scroll_focus", "HScrollBar", hs)
	for n in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(n, "HScrollBar", hg)
	# Markeringen i lister: dyb rød-brun, så den passer til pergamentet.
	var sel := StyleBoxFlat.new()
	sel.bg_color = Color(0.36, 0.13, 0.08)
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(0.85, 0.72, 0.5, 0.6)
	for n in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		t.set_stylebox(n, "ItemList", sel)
	t.set_stylebox("hovered", "ItemList", hov)
	t.set_stylebox("hover", "PopupMenu", sel)


## Grå flade med 3D-kant (lys øverst/venstre, mørk nederst/højre ligner vi med to farver).
static func _bevel(bg: Color, sunken: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 2
	s.border_width_top = 2
	s.border_width_right = 2
	s.border_width_bottom = 2
	s.border_color = SHADOW if sunken else Color(0.38, 0.38, 0.38)
	s.shadow_size = 0
	return s


static func button(text: String, cb: Callable, min_w: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if min_w > 0:
		b.custom_minimum_size.x = min_w
	b.pressed.connect(cb)
	return b


static func label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func wrap_label(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	return l


static func vbox(sep: int = 6) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func hbox(sep: int = 6) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


static func panel() -> PanelContainer:
	return PanelContainer.new()


static func margin(m: int = 24) -> MarginContainer:
	var mc := MarginContainer.new()
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, m)
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	return mc


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func hp_color(c: Dictionary) -> Color:
	if not c["alive"]:
		return BAD
	var frac := float(c["hp"]) / maxf(1.0, float(c["max_hp"]))
	if frac < 0.3:
		return BAD
	if frac < 0.6:
		return Color(0.6, 0.4, 0.0)
	return GOOD


## Skrivebordet bag vinduerne: originalens stenmønster, ellers gråt.
static func desktop() -> Control:
	var tex := MordorPics.ui_texture("bg")
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.stretch_mode = TextureRect.STRETCH_TILE
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.set_meta("desktop", true)
		return tr
	var cr := ColorRect.new()
	cr.color = Color(0.45, 0.45, 0.45)
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr.set_meta("desktop", true)
	return cr


## Et vindue med titelbjælke som i originalen. Indholdet lægges i window_body(vindue).
static func window(title: String, body_bg: Color = FACE) -> PanelContainer:
	var w := PanelContainer.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	w.add_child(v)
	var bar := PanelContainer.new()
	if skinned:
		w.add_theme_stylebox_override("panel", skin_box("window", [24, 24, 24, 24], [8, 8, 8, 8]))
		bar.add_theme_stylebox_override("panel", skin_box("titlebar", [12, 4, 12, 4], [14, 3, 14, 3]))
	else:
		var frame := _bevel(body_bg, false)
		frame.set_content_margin_all(2)
		w.add_theme_stylebox_override("panel", frame)
		var bs := StyleBoxFlat.new()
		bs.bg_color = TITLE
		bs.content_margin_left = 6
		bs.content_margin_top = 1
		bs.content_margin_bottom = 1
		bar.add_theme_stylebox_override("panel", bs)
	var tl := label(title, 14, SKIN_TITLE if skinned else Color.WHITE)
	tl.name = "Title"
	bar.add_child(tl)
	v.add_child(bar)
	var body := MarginContainer.new()
	body.name = "Body"
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		body.add_theme_constant_override(side, 6)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(body)
	return w


static func window_body(w: PanelContainer) -> MarginContainer:
	return w.get_child(0).get_node("Body")


static func set_window_title(w: PanelContainer, title: String) -> void:
	var l: Label = w.get_child(0).get_child(0).get_node("Title")
	l.text = title


## Placér et vindue fast på skrivebordet (forankret i procent af skærmen).
static func place(c: Control, left: float, top: float, right: float, bottom: float) -> Control:
	c.anchor_left = left
	c.anchor_top = top
	c.anchor_right = right
	c.anchor_bottom = bottom
	c.offset_left = 4
	c.offset_top = 4
	c.offset_right = -4
	c.offset_bottom = -4
	return c


## Billedknap som originalens bygninger: billede med navn under.
## Genvejstast som originalens "&"-bogstaver: Alt+bogstav trykker knappen, og bogstavet
## (første forekomst i teksten) bliver understreget på `shown` (knappen selv, eller en etiket).
static func access(b: BaseButton, letter: String, shown: Control = null) -> BaseButton:
	b.set_meta("access", letter.to_lower())
	b.add_to_group("access_keys")
	var s: Control = shown if shown != null else b
	s.draw.connect(_underline.bind(s, letter))
	s.queue_redraw()
	return b


static func _underline(s: Control, letter: String) -> void:
	var text := s.atr(String(s.get("text")))
	var i := text.to_lower().find(letter.to_lower())
	if i < 0:
		return
	var font: Font = s.get_theme_font("font")
	var fs: int = s.get_theme_font_size("font_size")
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x0 := 0.0
	var align: int = (s as Button).alignment if s is Button else (s as Label).horizontal_alignment
	if s is Button:
		var sb: StyleBox = s.get_theme_stylebox("normal")
		if align == HORIZONTAL_ALIGNMENT_LEFT:
			x0 = sb.get_margin(SIDE_LEFT)
		else:
			x0 = (s.size.x - w) / 2.0
	elif align == HORIZONTAL_ALIGNMENT_CENTER:
		x0 = (s.size.x - w) / 2.0
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x0 = s.size.x - w
	var px := x0 + font.get_string_size(text.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var lw := font.get_string_size(text.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var top := (s.size.y - font.get_height(fs)) / 2.0 if s is Button else 0.0
	var y := roundf(top + font.get_ascent(fs) + 2.0)
	var col: Color = s.get_theme_color("font_color")
	s.draw_line(Vector2(px, y), Vector2(px + lw, y), col, 1.0)


## Alt+bogstav: tryk den første synlige, aktive knap med det bogstav. Sand hvis en blev trykket.
static func press_access(tree: SceneTree, letter: String) -> bool:
	# Er en bygning åben som popup i byen, gælder genvejene kun den.
	var scope: Node = null
	for p in tree.get_nodes_in_group("popup_root"):
		if (p as Control).is_visible_in_tree():
			scope = p
	for n in tree.get_nodes_in_group("access_keys"):
		var b := n as BaseButton
		if b == null or b.disabled or not b.is_visible_in_tree():
			continue
		if scope != null and not scope.is_ancestor_of(b):
			continue
		if String(b.get_meta("access", "")) == letter:
			b.pressed.emit()
			return true
	return false


static func picture_button(tex: Texture2D, text: String, cb: Callable, size: Vector2 = Vector2(120, 87), key: String = "") -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	if tex != null:
		var tb := TextureButton.new()
		tb.texture_normal = tex
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.custom_minimum_size = size
		tb.focus_mode = Control.FOCUS_NONE
		tb.pressed.connect(cb)
		add_frame(tb, "town")
		v.add_child(tb)
		var l := label(text, 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Teksten under billedet kan også klikkes.
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		l.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		l.gui_input.connect(func(ev: InputEvent):
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				tb.pressed.emit())
		v.add_child(l)
		if key != "":
			access(tb, key, l)
	else:
		var b := button(text, cb)
		b.custom_minimum_size = size + Vector2(0, 18)
		v.add_child(b)
		if key != "":
			access(b, key)
	return v



## Moderne udseende: en ramme fra skin'ens vindueskant lagt oven på et billede (portræt,
## bygning). Rammen dækker billedets yderste kant og tager ingen plads i layoutet.
## kind = "portrait" eller "town" bruger frame_<kind>.png, hvis den findes, ellers den fælles frame.png.
static func add_frame(pic: Control, kind: String = "") -> void:
	if not skinned:
		return
	var sb: StyleBoxTexture = null
	if kind != "":
		sb = skin_box("frame_" + kind, [22, 22, 22, 22], [0, 0, 0, 0])
	if sb == null:
		sb = skin_box("frame", [22, 22, 22, 22], [0, 0, 0, 0])
	if sb == null:
		return
	sb.draw_center = false
	var fr := Panel.new()
	fr.add_theme_stylebox_override("panel", sb)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.add_child(fr)


## Faneknap som originalens faneblade: den aktive er lysere og har fed-agtig mørk tekst.
static func tab_button(text: String, active: bool, cb: Callable) -> Button:
	var b := button(text, cb)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)
	b.clip_text = true
	if skinned:
		var tn := skin_box("tab_selected" if active else "tab", [12, 10, 12, 4], [10, 4, 10, 3])
		for n in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(n, tn)
		return b
	if active:
		var st := _bevel(Color(0.94, 0.94, 0.94), false)
		st.content_margin_top = 3
		st.content_margin_bottom = 3
		for n in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(n, st)
	return b


## Gruppe med blå overskrift og ramme, som i General Store og Options.
static func group(title: String) -> VBoxContainer:
	var outer := vbox(2)
	outer.add_child(label(title, 16, GOLD))
	var p := PanelContainer.new()
	var st: StyleBox = skin_box("panel", [12, 12, 12, 12], [10, 10, 10, 10]) if skinned else null
	if st == null:
		var sf := _bevel(FACE, true)
		sf.set_content_margin_all(8)
		st = sf
	p.add_theme_stylebox_override("panel", st)
	outer.add_child(p)
	var inner := vbox(6)
	inner.name = "Inner"
	p.add_child(inner)
	return outer


static func group_body(g: VBoxContainer) -> VBoxContainer:
	return g.get_child(1).get_node("Inner")


## Gråt visningsfelt (ikke til at skrive i), som originalens mørkegrå felter.
static func field(text: String = "", min_w: int = 120) -> Label:
	var l := label(text, 14)
	l.custom_minimum_size.x = min_w
	l.clip_text = true
	if skinned:
		l.add_theme_stylebox_override("normal", skin_box("field", [8, 8, 8, 8], [5, 3, 5, 3]))
		return l
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.7, 0.7, 0.7)
	st.border_color = SHADOW
	st.set_border_width_all(1)
	st.set_content_margin_all(3)
	l.add_theme_stylebox_override("normal", st)
	return l


## Række med navn til venstre og værdi til højre (teksten klippes, så den altid passer).
static func row(name: String, value: String, size: int = 14, color: Color = TEXT) -> HBoxContainer:
	var r := hbox(4)
	var a := label(name, size)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a.clip_text = true
	r.add_child(a)
	var v := label(value, size, color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(v)
	return r


## Et vindue midt på skærmen, der tilpasser sig indholdet. Returnerer [overlay, vindue].
static func centered_window(title: String) -> Array:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	var w := window(title)
	cc.add_child(w)
	return [cc, w]


static func yellow_panel() -> PanelContainer:
	var p := PanelContainer.new()
	if skinned:
		p.add_theme_stylebox_override("panel", skin_box("field", [8, 8, 8, 8], [6, 6, 6, 6]))
		return p
	var st := StyleBoxFlat.new()
	st.bg_color = INFO_BG
	st.border_color = SHADOW
	st.set_border_width_all(2)
	st.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", st)
	return p


## Skift af udseende: et billede af skærmen, som den er nu, lægges øverst og toner ud,
## mens den nye skærm bygges nedenunder (overtoning i stedet for et hop).
static func crossfade(tree: SceneTree, secs: float = 0.45) -> void:
	var vp := tree.root.get_viewport()
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tr)
	tree.root.add_child(layer)
	var tw := layer.create_tween()
	# Lidt ventetid, så den nye skærm (og 3D-billedet) når at blive tegnet under billedet.
	tw.tween_interval(0.2)
	tw.tween_property(tr, "modulate:a", 0.0, secs)
	tw.tween_callback(layer.queue_free)



# --- Dialoger: kun én ad gangen ------------------------------------------------------
## Godot tillader kun én "exclusive" dialog pr. vindue. Åbnes en ny, mens en anden er åben,
## kommer fejlen "parent window already has another exclusive child", og det kan få spillet
## til at gå ned. Derfor venter en ny dialog i kø, til den åbne lukkes.
static var _dialog_queue: Array = []


## Vis dialogen centreret (som popup_centered) og markér OK-knappen for controlleren. Er der
## allerede en dialog åben i samme vindue, vises den først, når den åbne er lukket.
static func popup_dialog(d: Window, min_size: Vector2i = Vector2i.ZERO) -> void:
	if d == null or not d.is_inside_tree():
		return
	var busy := dialog_blocker(d)
	if busy != null:
		_dialog_queue.append([d, min_size])
		_watch(busy)
		return
	if pad_ui and d is AcceptDialog:
		PadHud.style_dialog(d as AcceptDialog)
	d.popup_centered(min_size)
	if d is AcceptDialog:
		Pad.focus_dialog(d as AcceptDialog)


## Den åbne dialog, der spærrer for `d` (samme forældrevindue), eller null.
static func dialog_blocker(d: Window) -> Window:
	var parent := d.get_parent()
	if parent == null:
		return null
	var host := parent.get_window()
	for w in host.find_children("*", "Window", true, false):
		var win := w as Window
		if win == d or not win.visible or not win.exclusive:
			continue
		if win.get_parent() != null and win.get_parent().get_window() == host:
			return win
	return null


static func _watch(w: Window) -> void:
	if w.has_meta("dlg_watch"):
		return
	w.set_meta("dlg_watch", true)
	w.visibility_changed.connect(func(): _pump_dialogs.call_deferred())
	w.tree_exiting.connect(func(): _pump_dialogs.call_deferred())


## Vis den næste dialog i køen, når der er plads.
static func _pump_dialogs() -> void:
	var rest: Array = []
	for item in _dialog_queue:
		var d: Window = item[0] if is_instance_valid(item[0]) else null
		if d == null or not d.is_inside_tree() or d.is_queued_for_deletion():
			continue
		if not rest.is_empty():
			rest.append(item)
			continue
		var busy := dialog_blocker(d)
		if busy != null:
			_watch(busy)
			rest.append(item)
			continue
		if pad_ui and d is AcceptDialog:
			PadHud.style_dialog(d as AcceptDialog)
		d.popup_centered(item[1])
		_watch(d)
		if d is AcceptDialog:
			Pad.focus_dialog(d as AcceptDialog)
		rest.append(null)   # én ad gangen: resten venter på, at denne lukkes
	rest.erase(null)
	_dialog_queue = rest

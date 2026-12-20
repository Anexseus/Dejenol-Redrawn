class_name Pad
extends RefCounted
## Controller-understøttelse (Xbox/PlayStation/Steam Deck). Når der trykkes på en controller,
## kan alle knapper og lister vælges med D-pad/venstre pind (gul ramme), A vælger og B går
## tilbage. I dybet styrer dungeon.gd selv knapperne (se _pad_button).
##
##   Byen og bygningerne: D-pad/pind = flyt markering, A = vælg, B = Exit/tilbage,
##                        LB/RB = forrige/næste karakter, Start = Game Options.

static var active := false:
	set(v):
		active = v
		if v:
			layout_pad = true
			_mouse_run = 0.0
		if UI.focus_box != null:
			UI.focus_box.border_color.a = 1.0 if v else 0.0

## Hvilket layout spilleren bruger lige nu (Display.pad_layout = "auto"). Skifter til controller
## ved første knaptryk og først tilbage ved et museklik, en tast eller en tydelig musebevægelse,
## så et lille puf til musen ikke bygger skærmen om.
static var layout_pad := false
static var _mouse_run := 0.0
const MOUSE_BACK := 120.0   # så mange pixels skal musen flyttes, før layoutet skifter tilbage


## Kaldes med al input, før skærmene får den (PadWatch i main.gd).
static func note_input(ev: InputEvent) -> void:
	if is_pad(ev):
		layout_pad = true
		_mouse_run = 0.0
		return
	if not layout_pad:
		return
	if ev is InputEventMouseMotion:
		_mouse_run += (ev as InputEventMouseMotion).relative.length()
		if _mouse_run >= MOUSE_BACK:
			layout_pad = false
	elif ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		layout_pad = false
	elif ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		layout_pad = false
	elif ev is InputEventScreenTouch:
		layout_pad = false


## Er det en controller-hændelse, der tæller (knap ned eller pind langt nok ud)?
static func is_pad(ev: InputEvent) -> bool:
	if ev is InputEventJoypadButton:
		return (ev as InputEventJoypadButton).pressed
	if ev is InputEventJoypadMotion:
		return absf((ev as InputEventJoypadMotion).axis_value) > 0.5
	return false


## Gør alle knapper, lister osv. under `root` valgbare (kun når en controller bruges).
static func enable_focus(root: Node) -> void:
	if not active or root == null:
		return
	_walk(root)


static func _walk(n: Node) -> void:
	if n is Control:
		var c := n as Control
		if c.has_meta("pad_skip"):
			pass
		elif c is BaseButton or c is ItemList or c is OptionButton or c is LineEdit or c is Slider:
			if c.focus_mode == Control.FOCUS_NONE:
				c.focus_mode = Control.FOCUS_ALL
			if c is TextureButton and not c.has_meta("pad_outline"):
				c.set_meta("pad_outline", true)
				c.draw.connect(_outline.bind(c))
				c.focus_entered.connect(c.queue_redraw)
				c.focus_exited.connect(c.queue_redraw)
	for ch in n.get_children():
		_walk(ch)


## Faste controller-retninger: `link(a, SIDE_TOP, b)` = op fra a går til b.
static func link(a: Control, side: int, b: Control) -> void:
	if a == null or b == null:
		return
	var p := a.get_path_to(b)
	match side:
		SIDE_TOP: a.focus_neighbor_top = p
		SIDE_BOTTOM: a.focus_neighbor_bottom = p
		SIDE_LEFT: a.focus_neighbor_left = p
		SIDE_RIGHT: a.focus_neighbor_right = p


## Op/ned-kæde gennem `list` (første op og sidste ned bliver stående).
static func chain(list: Array) -> void:
	for i in list.size():
		var c: Control = list[i]
		link(c, SIDE_TOP, list[maxi(i - 1, 0)])
		link(c, SIDE_BOTTOM, list[mini(i + 1, list.size() - 1)])


## Venstre/højre-kæde gennem `list`.
static func row(list: Array) -> void:
	for i in list.size():
		var c: Control = list[i]
		link(c, SIDE_LEFT, list[maxi(i - 1, 0)])
		link(c, SIDE_RIGHT, list[mini(i + 1, list.size() - 1)])


static func _outline(c: Control) -> void:
	if c.has_focus():
		c.draw_rect(Rect2(Vector2.ZERO, c.size).grow(-1), Color(1.0, 0.85, 0.1), false, 3.0)


## Første synlige, valgbare kontrol under `root`, så noget altid er markeret.
static func first_focusable(root: Node) -> Control:
	if root is Control:
		var c := root as Control
		if c.is_visible_in_tree() and c.focus_mode != Control.FOCUS_NONE \
				and (c is BaseButton or c is ItemList) and not (c is BaseButton and (c as BaseButton).disabled):
			return c
	for ch in root.get_children():
		var f := first_focusable(ch)
		if f != null:
			return f
	return null


## En dialog med controller: OK-knappen markeres, så A virker med det samme.
static func focus_dialog(d: AcceptDialog) -> void:
	if not active or d == null:
		return
	enable_focus(d)
	if d.get_ok_button().focus_mode == Control.FOCUS_NONE and d.has_meta("pad_styled"):
		return   # PadHud.style_dialog: A og B virker uden markering
	d.get_ok_button().focus_mode = Control.FOCUS_ALL
	d.get_ok_button().call_deferred("grab_focus")

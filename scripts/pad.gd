class_name Pad
extends RefCounted
## Controller support (Xbox/PlayStation/Steam Deck). When a controller button is pressed,
## all buttons and lists can be selected with the D-pad/left stick (yellow frame), A selects and B goes
## back. In the dungeon dungeon.gd handles the buttons itself (see _pad_button).
##
##   Town and buildings: D-pad/stick = move highlight, A = select, B = Exit/back,
##                        LB/RB = previous/next character, Start = Game Options.

static var active := false:
	set(v):
		active = v
		if v:
			layout_pad = true
			_mouse_run = 0.0
		if UI.focus_box != null:
			UI.focus_box.border_color.a = 1.0 if v else 0.0

## Which layout the player uses right now (Display.pad_layout = "auto"). Switches to controller
## at the first button press and only back at a mouse click, a key or a clear mouse movement,
## so a small nudge of the mouse does not rebuild the screen.
static var layout_pad := false
static var _mouse_run := 0.0
const MOUSE_BACK := 120.0   # the mouse must move this many pixels before the layout switches back


## Called with all input before the screens get it (PadWatch in main.gd).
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


## Is it a controller event that counts (button down or stick far enough out)?
static func is_pad(ev: InputEvent) -> bool:
	if ev is InputEventJoypadButton:
		return (ev as InputEventJoypadButton).pressed
	if ev is InputEventJoypadMotion:
		return absf((ev as InputEventJoypadMotion).axis_value) > 0.5
	return false


## Make all buttons, lists etc. under `root` selectable (only when a controller is used).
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


## Fixed controller directions: `link(a, SIDE_TOP, b)` = up from a goes to b.
static func link(a: Control, side: int, b: Control) -> void:
	if a == null or b == null:
		return
	var p := a.get_path_to(b)
	match side:
		SIDE_TOP: a.focus_neighbor_top = p
		SIDE_BOTTOM: a.focus_neighbor_bottom = p
		SIDE_LEFT: a.focus_neighbor_left = p
		SIDE_RIGHT: a.focus_neighbor_right = p


## Up/down chain through `list` (the first up and the last down stay put).
static func chain(list: Array) -> void:
	for i in list.size():
		var c: Control = list[i]
		link(c, SIDE_TOP, list[maxi(i - 1, 0)])
		link(c, SIDE_BOTTOM, list[mini(i + 1, list.size() - 1)])


## Left/right chain through `list`.
static func row(list: Array) -> void:
	for i in list.size():
		var c: Control = list[i]
		link(c, SIDE_LEFT, list[maxi(i - 1, 0)])
		link(c, SIDE_RIGHT, list[mini(i + 1, list.size() - 1)])


static func _outline(c: Control) -> void:
	if c.has_focus():
		c.draw_rect(Rect2(Vector2.ZERO, c.size).grow(-1), Color(1.0, 0.85, 0.1), false, 3.0)


## The first visible, selectable control under `root`, so something is always highlighted.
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


## A dialog with a controller: the OK button is highlighted, so A works right away.
static func focus_dialog(d: AcceptDialog) -> void:
	if not active or d == null:
		return
	enable_focus(d)
	if d.get_ok_button().focus_mode == Control.FOCUS_NONE and d.has_meta("pad_styled"):
		return   # PadHud.style_dialog: A and B work without a highlight
	d.get_ok_button().focus_mode = Control.FOCUS_ALL
	d.get_ok_button().call_deferred("grab_focus")

class_name PadKeyboard
extends Control
## On-screen keyboard for the controller: D-pad or left stick moves, A types the character,
## X deletes, Y is space, LB switches upper/lower case, Start/Menu is done, B cancels.
## A real keyboard works too. Used by Create Character and by all text fields when
## A is pressed on them with the controller (PadKeyboard.for_line_edit).

const ROWS := [
	["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
	["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "å"],
	["a", "s", "d", "f", "g", "h", "j", "k", "l", "æ", "ø"],
	["z", "x", "c", "v", "b", "n", "m", "-", "'", "."],
	["SHIFT", "SPACE", "DEL", "OK"],
]
const SPECIAL := {"SHIFT": "Aa", "SPACE": "Space", "DEL": "⌫", "OK": "OK"}

var text := ""
var secret := false
var max_len := 16
var on_done: Callable
var on_cancel: Callable
var title := ""
var _upper := true   # first letter upper case
var _row := 1
var _col := 0
var _keys: Array = []   # [row][column] -> PanelContainer
var _shown: Label
var _wait := 0.0
var _plate: StyleBox
var _plate_sel: StyleBox


static func open(parent: Node, p_title: String, p_text: String, p_secret: bool, p_max: int,
		done: Callable, cancel: Callable = Callable()) -> PadKeyboard:
	var k := PadKeyboard.new()
	k.title = p_title
	k.text = p_text
	k.secret = p_secret
	k.max_len = p_max if p_max > 0 else 32
	k.on_done = done
	k.on_cancel = cancel
	k._upper = p_text == ""
	parent.add_child(k)
	return k


## The text field gets the text when you press OK (text_changed and text_submitted are sent).
static func for_line_edit(le: LineEdit) -> PadKeyboard:
	var t := le.placeholder_text if le.placeholder_text != "" else Lang.t("Skriv")
	return open(le.get_tree().root, t, le.text, le.secret, le.max_length, func(s: String):
		if not is_instance_valid(le):
			return
		le.text = s
		le.caret_column = s.length()
		le.text_changed.emit(s)
		le.text_submitted.emit(s)
		le.grab_focus())


static func is_open(tree: SceneTree) -> bool:
	for n in tree.root.find_children("*", "PadKeyboard", true, false):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			return true
	return false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 100
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var panel := PanelContainer.new()
	var pb := PadHud.box("panel_dark", 40, [34, 26, 34, 24])
	if pb != null:
		panel.add_theme_stylebox_override("panel", pb)
	cc.add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	var tl := UI.label(title, 20, Color(1.0, 0.83, 0.42))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	var field := PanelContainer.new()
	var fb := PadHud.box2("tab_plate", 18, 10, [20, 8, 20, 8])
	if fb != null:
		field.add_theme_stylebox_override("panel", fb)
	v.add_child(field)
	_shown = UI.label("", 22, PadHud.TEXT)
	_shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shown.custom_minimum_size = Vector2(520, 34)
	_shown.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	field.add_child(_shown)
	_plate = PadHud.box2("tab_plate", 18, 10, [6, 4, 6, 4])
	_plate_sel = PadHud.box2("row_selected", 24, 12, [6, 4, 6, 4])
	for r in ROWS.size():
		var row := UI.hbox(6)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(row)
		var keys := []
		for kname in ROWS[r]:
			var p := PanelContainer.new()
			var wide := SPECIAL.has(kname)
			p.custom_minimum_size = Vector2(130 if kname == "SPACE" else (92 if wide else 46), 44)
			var l := UI.label("", 20, PadHud.TEXT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			p.add_child(l)
			p.mouse_filter = Control.MOUSE_FILTER_STOP
			var rr: int = r
			var ci: int = keys.size()
			p.gui_input.connect(func(ev: InputEvent):
				var mb := ev as InputEventMouseButton
				if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_row = rr
					_col = ci
					_press())
			row.add_child(p)
			keys.append(p)
		_keys.append(keys)
	var prompts := UI.hbox(16)
	prompts.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(prompts)
	for e in [["A", "Skriv"], ["X", "Slet"], ["Y", "Mellemrum"], ["LB", "Store/små"], ["MENU", "Færdig"], ["B", "Fortryd"]]:
		var h := UI.hbox(5)
		h.add_child(PadHud.glyph(String(e[0]), 13))
		var l2 := UI.label(Lang.t(String(e[1])), 15, PadHud.TEXT)
		l2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l2)
		prompts.add_child(h)
	_paint()


func _paint() -> void:
	for r in _keys.size():
		for c in (_keys[r] as Array).size():
			var p: PanelContainer = _keys[r][c]
			var sel: bool = r == _row and c == _col
			var st: StyleBox = _plate_sel if sel and _plate_sel != null else _plate
			if st != null:
				p.add_theme_stylebox_override("panel", st)
			var kname: String = ROWS[r][c]
			var l: Label = p.get_child(0)
			l.text = String(SPECIAL.get(kname, kname.to_upper() if _upper else kname))
			l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45) if sel else PadHud.TEXT)
			if kname == "SHIFT" and _upper:
				l.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
	var t := "•".repeat(text.length()) if secret else text
	_shown.text = t + "_"


func _move(dr: int, dc: int) -> void:
	if dr != 0:
		# Keep roughly the same horizontal position when the rows have different lengths.
		var frac := float(_col) / maxf(1.0, float((_keys[_row] as Array).size() - 1))
		_row = posmod(_row + dr, _keys.size())
		_col = roundi(frac * float((_keys[_row] as Array).size() - 1))
	else:
		_col = posmod(_col + dc, (_keys[_row] as Array).size())
	_paint()


func _type(s: String) -> void:
	if text.length() >= max_len:
		return
	text += s
	if _upper and s.strip_edges() != "":
		_upper = false
	_paint()


func _press() -> void:
	var kname: String = ROWS[_row][_col]
	match kname:
		"SHIFT":
			_upper = not _upper
			_paint()
		"SPACE":
			_type(" ")
		"DEL":
			_del()
		"OK":
			_finish()
		_:
			_type(kname.to_upper() if _upper else kname)


func _del() -> void:
	if text != "":
		text = text.substr(0, text.length() - 1)
		_upper = text == ""
	_paint()


func _finish() -> void:
	queue_free()
	if on_done.is_valid():
		on_done.call(text.strip_edges())


func _cancel() -> void:
	queue_free()
	if on_cancel.is_valid():
		on_cancel.call()


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion():
		return
	var jb := event as InputEventJoypadButton
	if jb != null:
		get_viewport().set_input_as_handled()
		if not jb.pressed:
			return
		match jb.button_index:
			JOY_BUTTON_DPAD_UP:
				_move(-1, 0)
			JOY_BUTTON_DPAD_DOWN:
				_move(1, 0)
			JOY_BUTTON_DPAD_LEFT:
				_move(0, -1)
			JOY_BUTTON_DPAD_RIGHT:
				_move(0, 1)
			JOY_BUTTON_A:
				_press()
			JOY_BUTTON_X:
				_del()
			JOY_BUTTON_Y:
				_type(" ")
			JOY_BUTTON_LEFT_SHOULDER:
				_upper = not _upper
				_paint()
			JOY_BUTTON_START:
				_finish()
			JOY_BUTTON_B:
				_cancel()
		return
	if event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		return
	var k := event as InputEventKey
	if k != null and k.pressed:
		get_viewport().set_input_as_handled()
		match k.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				_finish()
			KEY_ESCAPE:
				_cancel()
			KEY_BACKSPACE:
				_del()
			_:
				if k.unicode > 31:
					_type(char(k.unicode))


## Left stick held out: move with a small pause, as when a key is held down.
func _process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if v.length() < 0.55:
		_wait = 0.0
		return
	if _wait > 0.0:
		return
	_wait = 0.2
	if absf(v.x) > absf(v.y):
		_move(0, 1 if v.x > 0 else -1)
	else:
		_move(1 if v.y > 0 else -1, 0)

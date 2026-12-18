class_name WinLayout
extends RefCounted
## Flytbare vinduer i byen og i dybet: træk i titellinjen for at flytte, træk i en kant
## eller et hjørne for at ændre størrelsen. Placeringen gemmes pr. skærm i layout.json
## (som brøkdele af skærmen, så den passer ved enhver opløsning).
## Klassisk og Modern UI har hver sine placeringer: Modern gemmes under "<skærm>@modern".
## Ved første start efter opdelingen kopieres de gamle placeringer til begge udseender.

const FILE := "user://layout.json"
## Hvor tæt på kanten (i punkter) man skal være for at ændre størrelse.
const EDGE := 9.0
const MIN_W := 170.0
const MIN_H := 90.0
const GROUP := "wl_windows"

static var _data := {}
static var _loaded := false

static var _drag_w: Control = null
static var _drag_mode := 0  # bit 1 venstre, 2 top, 4 højre, 8 bund; 15 = flyt
static var _start_mouse := Vector2.ZERO
static var _start := [0.0, 0.0, 0.0, 0.0]


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(FILE):
		var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if d is Dictionary:
			_data = d
	if not _data.has("split_ui"):
		for k in _data.keys():
			if not String(k).ends_with("@modern") and _data[k] is Dictionary:
				_data[String(k) + "@modern"] = (_data[k] as Dictionary).duplicate(true)
		_data["split_ui"] = true


static func _save() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))


static func _skey(screen: String) -> String:
	return screen + "@modern" if Display.modern else screen


## Den gemte placering for vinduet `id` i det nuværende udseende.
static func _saved(screen: String, id: String):
	return (_data.get(_skey(screen), {}) as Dictionary).get(id)


static func _anchors(w: Control) -> Array:
	return [w.anchor_left, w.anchor_top, w.anchor_right, w.anchor_bottom]


static func _apply(w: Control, a: Array) -> void:
	w.anchor_left = float(a[0])
	w.anchor_top = float(a[1])
	w.anchor_right = float(a[2])
	w.anchor_bottom = float(a[3])


## Gør et vindue (fra UI.window, allerede placeret med UI.place) flytbart.
## `screen` + `id` er nøglen, placeringen gemmes under.
static func manage(w: PanelContainer, screen: String, id: String) -> void:
	_load()
	w.set_meta("wl_default", _anchors(w))
	w.set_meta("wl_key", [screen, id])
	if not w.is_in_group(GROUP):
		w.add_to_group(GROUP)
	var saved = _saved(screen, id)
	if saved is Array and (saved as Array).size() == 4:
		_apply(w, saved)
	if w.has_meta("wl_managed"):
		return
	w.set_meta("wl_managed", true)
	w.mouse_filter = Control.MOUSE_FILTER_STOP
	# Kanterne ligger i rammens og Body'ens margen: lad dem sende musen videre til vinduet.
	(w.get_child(0) as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	UI.window_body(w).mouse_filter = Control.MOUSE_FILTER_PASS
	var bar: Control = w.get_child(0).get_child(0)
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.tooltip_text = Lang.t("Træk for at flytte vinduet. Træk i kanten for at ændre størrelsen.")
	bar.gui_input.connect(func(ev: InputEvent): _on_input(ev, w, 15))
	w.gui_input.connect(func(ev: InputEvent): _on_input(ev, w, -1))
	w.draw.connect(_draw_grip.bind(w))


## Et vindue i en bygning, der som udgangspunkt står hvor `like` (byens vindue) står, men
## husker sin egen placering for netop den bygning under nøglen `id`.
static func manage_like(w: PanelContainer, like: Control, screen: String, id: String) -> void:
	if like == null or not like.has_meta("wl_key"):
		return
	_apply(w, _anchors(like))
	w.offset_left = like.offset_left
	w.offset_top = like.offset_top
	w.offset_right = like.offset_right
	w.offset_bottom = like.offset_bottom
	manage(w, screen, id)
	w.set_meta("wl_default", like.get_meta("wl_default"))


## Gem placeringen af `w` igen (fx efter et midlertidigt stort kort).
static func restore(w: Control) -> void:
	if not w.has_meta("wl_key"):
		return
	var key: Array = w.get_meta("wl_key")
	var saved = _saved(key[0], key[1])
	_apply(w, saved if saved is Array else w.get_meta("wl_default"))


## Alle vinduer tilbage til standardplaceringen (og glem de gemte).
static func reset_all(tree: SceneTree) -> void:
	_load()
	# Kun det nuværende udseende; det andet beholder sine placeringer.
	for k in _data.keys():
		if k != "split_ui" and String(k).ends_with("@modern") == Display.modern:
			_data.erase(k)
	_save()
	if tree == null:
		return
	for n in tree.get_nodes_in_group(GROUP):
		var w := n as Control
		if w != null and w.has_meta("wl_default"):
			_apply(w, w.get_meta("wl_default"))


static func _zone(w: Control, local: Vector2) -> int:
	var m := 0
	if local.x <= EDGE:
		m |= 1
	if local.y <= EDGE:
		m |= 2
	if local.x >= w.size.x - EDGE:
		m |= 4
	if local.y >= w.size.y - EDGE:
		m |= 8
	return m


static func _cursor(m: int) -> Control.CursorShape:
	if m == 15:
		return Control.CURSOR_MOVE
	if m == (1 | 2) or m == (4 | 8):
		return Control.CURSOR_FDIAGSIZE
	if m == (4 | 2) or m == (1 | 8):
		return Control.CURSOR_BDIAGSIZE
	if m & 5:
		return Control.CURSOR_HSIZE
	if m & 10:
		return Control.CURSOR_VSIZE
	return Control.CURSOR_ARROW


static func _on_input(ev: InputEvent, w: Control, mode: int) -> void:
	var mb := ev as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var m := mode if mode >= 0 else _zone(w, mb.position)
			if m == 0:
				return
			_drag_w = w
			_drag_mode = m
			_start_mouse = mb.global_position
			_start = _anchors(w)
			w.move_to_front()
			w.accept_event()
		elif _drag_w == w:
			_drag_w = null
			_store(w)
			w.accept_event()
		return
	var mm := ev as InputEventMouseMotion
	if mm == null:
		return
	if _drag_w != w:
		if mode < 0:
			w.mouse_default_cursor_shape = _cursor(_zone(w, mm.position))
		return
	var parent := w.get_parent_control()
	if parent == null or parent.size.x <= 0.0 or parent.size.y <= 0.0:
		return
	var d := (mm.global_position - _start_mouse) / parent.size
	var a: Array = _start.duplicate()
	var mw := MIN_W / parent.size.x
	var mh := MIN_H / parent.size.y
	if _drag_mode == 15:
		var wdt := float(a[2]) - float(a[0])
		var hgt := float(a[3]) - float(a[1])
		var nx := clampf(float(a[0]) + d.x, 0.0, 1.0 - wdt)
		var ny := clampf(float(a[1]) + d.y, 0.0, 1.0 - hgt)
		a = [nx, ny, nx + wdt, ny + hgt]
	else:
		if _drag_mode & 1:
			a[0] = clampf(float(a[0]) + d.x, 0.0, float(a[2]) - mw)
		if _drag_mode & 4:
			a[2] = clampf(float(a[2]) + d.x, float(a[0]) + mw, 1.0)
		if _drag_mode & 2:
			a[1] = clampf(float(a[1]) + d.y, 0.0, float(a[3]) - mh)
		if _drag_mode & 8:
			a[3] = clampf(float(a[3]) + d.y, float(a[1]) + mh, 1.0)
	_apply(w, a)
	w.accept_event()


static func _store(w: Control) -> void:
	if not w.has_meta("wl_key"):
		return
	var key: Array = w.get_meta("wl_key")
	var sk := _skey(key[0])
	if not _data.has(sk):
		_data[sk] = {}
	_data[sk][key[1]] = _anchors(w)
	_save()


## Et lille greb i nederste højre hjørne, så man kan se, at vinduet kan trækkes større.
static func _draw_grip(w: Control) -> void:
	var c := Vector2(w.size.x - 3, w.size.y - 3)
	var col := Color(0.35, 0.35, 0.35)
	for i in 3:
		var o := 3.0 + i * 3.0
		w.draw_line(c - Vector2(o, 0), c - Vector2(0, o), col, 1.0)

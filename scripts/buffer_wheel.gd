class_name BufferWheel
extends Control
## Controller: the wheel with the selected character's ten buffers (left stick in the dungeon). The stick points
## at a slot, D-pad left/right moves one slot, and when the stick is released the buffer is used.
## Slot 0 (buffer 1) is at the top, and the rest follow clockwise. Pictures: own_art/ui/pad/wheel*.png.

const SLICES := 10
var entries: Array = []   # Game.hotkeys(): {} or {"label": ...}
var who := ""
var sel := -1
# Kept here: a texture that only lives in _draw is freed before it is drawn (then it turns white).
var _wheel_tex := PadHud.tex("wheel")
var _lit_tex := PadHud.tex("wheel_slice_lit")
var _gem := PadHud.tex("gem_blue")
var _icons := {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(c: Dictionary, list: Array) -> void:
	who = String(c.get("name", ""))
	entries = list
	queue_redraw()


## The stick points: pick the slot in that direction (a small movement does not change the choice).
func set_dir(v: Vector2) -> void:
	if v.length() < 0.5:
		return
	var a := atan2(v.y, v.x) + PI / 2.0   # 0 = up, clockwise
	var i := posmod(int(round(a / (TAU / SLICES))), SLICES)
	if i != sel:
		sel = i
		queue_redraw()


func step(d: int) -> void:
	sel = posmod((sel if sel >= 0 else 0) + d, SLICES)
	queue_redraw()


## The buffer to use, or -1 (nothing selected or an empty slot).
func chosen() -> int:
	if sel < 0 or sel >= entries.size() or (entries[sel] as Dictionary).is_empty():
		return -1
	return sel


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))
	var d := minf(size.x, size.y) * 0.62
	var c := size / 2.0 - Vector2(0, size.y * 0.03)
	var r := Rect2(c - Vector2(d, d) / 2.0, Vector2(d, d))
	var wheel := _wheel_tex
	if wheel != null:
		draw_texture_rect(wheel, r, false)
	else:
		draw_circle(c, d / 2.0, Color(0.2, 0.12, 0.06))
		draw_arc(c, d / 2.0, 0, TAU, 64, Color(0.79, 0.63, 0.35), 3.0)
	if sel >= 0:
		var lit := _lit_tex
		draw_set_transform(c, sel * TAU / SLICES, Vector2.ONE)
		if lit != null:
			draw_texture_rect(lit, Rect2(-Vector2(d, d) / 2.0, Vector2(d, d)), false, Color(1, 1, 1, 0.85))
		else:
			var h := TAU / SLICES / 2.0
			var pts := PackedVector2Array([Vector2.ZERO])
			for k in 9:
				var a := -PI / 2.0 - h + h * 2.0 * k / 8.0
				pts.append(Vector2(cos(a), sin(a)) * d * 0.46)
			draw_colored_polygon(pts, Color(0.85, 0.65, 0.2, 0.7))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := get_theme_default_font()
	var fs := int(clampf(d / 26.0, 11.0, 20.0))
	var isz := d * 0.12
	for i in SLICES:
		var a := -PI / 2.0 + i * TAU / SLICES
		var dir := Vector2(cos(a), sin(a))
		var e: Dictionary = entries[i] if i < entries.size() else {}
		var num := str(i + 1)
		var numcol := Color(1.0, 0.83, 0.42) if not e.is_empty() else Color(0.55, 0.45, 0.32)
		_text(font, c + dir * d * 0.405, num, fs, numcol)
		if e.is_empty():
			continue
		# An icon in the slot (the item's picture; a spell gets a blue stone with its initials).
		var ic := c + dir * d * 0.27
		var r2 := Rect2(ic - Vector2(isz, isz) / 2.0, Vector2(isz, isz))
		var tex: Texture2D = _icon(e)
		if tex != null:
			draw_texture_rect(tex, r2, false, Color(1, 1, 1) if i == sel or sel < 0 else Color(0.85, 0.85, 0.85))
		else:
			if _gem != null:
				draw_texture_rect(_gem, r2, false)
			else:
				draw_circle(ic, isz / 2.0, Color(0.18, 0.44, 0.75))
			_text(font, ic, _initials(String(e.get("label", ""))), int(isz * 0.36), Color.WHITE)
	# Below the wheel: who and what.
	var line := Lang.t("%s: peg med pinden, slip den for at bruge (B fortryder)") % who
	var ch := chosen()
	if ch >= 0:
		line = "%s: %s" % [who, String((entries[ch] as Dictionary).get("label", ""))]
	_text(font, Vector2(size.x / 2.0, r.end.y + fs * 2.0), line, fs + 4, Color(1.0, 0.92, 0.7))


func _text(font: Font, at: Vector2, t: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := at - Vector2(w / 2.0, -fs * 0.35)
	draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.9))
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## The item's icon (kept in _icons so it lives until it is drawn). null for spells.
func _icon(e: Dictionary) -> Texture2D:
	var id := String(e.get("id", ""))
	if String(e.get("kind", "")) == "spell":
		return MordorPics.spell_icon(id)
	if not _icons.has(id):
		_icons[id] = MordorPics.item_icon(id) if DB.ITEMS.has(id) else null
	return _icons[id]


## "Minor Heal (2 MP)" -> "MH".
static func _initials(t: String) -> String:
	var name := t.split(" (")[0]
	var out := ""
	for w in name.split(" ", false):
		if w.length() > 2 or out == "":
			out += w.substr(0, 1).to_upper()
	return out.substr(0, 3)

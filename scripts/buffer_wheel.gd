class_name BufferWheel
extends Control
## Controller: hjulet med den valgte karakters ti buffers (hold X i dybet). Højre eller venstre
## pind peger på et felt, D-pad venstre/højre går et felt, og når X slippes, bruges bufferen.
## Felt 0 (buffer 1) står øverst, og resten følger med uret. Billeder: own_art/ui/pad/wheel*.png.

const SLICES := 10
var entries: Array = []   # Game.hotkeys(): {} eller {"label": ...}
var who := ""
var sel := -1
# Holdes her: en tekstur, der kun lever i _draw, frigives, før den tegnes (så bliver den hvid).
var _wheel_tex := PadHud.tex("wheel")
var _lit_tex := PadHud.tex("wheel_slice_lit")


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(c: Dictionary, list: Array) -> void:
	who = String(c.get("name", ""))
	entries = list
	queue_redraw()


## Pinden peger: vælg feltet i den retning (en lille bevægelse ændrer ikke valget).
func set_dir(v: Vector2) -> void:
	if v.length() < 0.5:
		return
	var a := atan2(v.y, v.x) + PI / 2.0   # 0 = op, med uret
	var i := posmod(int(round(a / (TAU / SLICES))), SLICES)
	if i != sel:
		sel = i
		queue_redraw()


func step(d: int) -> void:
	sel = posmod((sel if sel >= 0 else 0) + d, SLICES)
	queue_redraw()


## Bufferen, der skal bruges, eller -1 (intet valgt eller tomt felt).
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
	for i in SLICES:
		var a := -PI / 2.0 + i * TAU / SLICES
		var p := c + Vector2(cos(a), sin(a)) * d * 0.33
		var e: Dictionary = entries[i] if i < entries.size() else {}
		var num := str((i + 1) % 10 if i < 9 else 10)
		var txt := String(e.get("label", "")) if not e.is_empty() else "-"
		if txt.length() > 13:
			txt = txt.substr(0, 12) + "…"
		var col := Color(1.0, 0.92, 0.7) if i == sel else (Color(0.95, 0.9, 0.8) if not e.is_empty() else Color(0.6, 0.55, 0.45))
		_text(font, p - Vector2(0, fs * 0.7), num, fs + 2, Color(1.0, 0.83, 0.42))
		_text(font, p + Vector2(0, fs * 0.6), txt, fs, col)
	# Under hjulet: hvem og hvad.
	var line := Lang.t("%s: vælg med pinden, slip X for at bruge") % who
	var ch := chosen()
	if ch >= 0:
		line = "%s: %s" % [who, String((entries[ch] as Dictionary).get("label", ""))]
	_text(font, Vector2(size.x / 2.0, r.end.y + fs * 2.0), line, fs + 4, Color(1.0, 0.92, 0.7))


func _text(font: Font, at: Vector2, t: String, fs: int, col: Color) -> void:
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := at - Vector2(w / 2.0, -fs * 0.35)
	draw_string_outline(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.9))
	draw_string(font, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

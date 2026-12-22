extends Control
## Draws the monster group in the combat window. All figures are drawn with simple shapes.

var monsters: Array = []
var flash := -1
var compact := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var n := monsters.size()
	if n == 0:
		return
	var slot := size.x / n
	var font := ThemeDB.fallback_font
	for i in n:
		var m: Dictionary = monsters[i]
		var cx := slot * (i + 0.5)
		var s := minf(slot * 0.32, size.y * 0.3) * float(m.get("size", 1.0))
		var c := Vector2(cx, size.y * 0.46)
		var col: Color = m["color"]
		if not m["alive"]:
			col = Color(col.r, col.g, col.b, 0.12)
		elif i == flash:
			col = col.lightened(0.6)
		var tex := MordorPics.monster_texture(m)
		if tex != null:
			# The original's picture of the monster
			var side := minf(slot * 0.86, size.y - 46.0)
			var r := Rect2(Vector2(cx - side / 2.0, 6), Vector2(side, side))
			var mod := Color(1, 1, 1, 1) if m["alive"] else Color(0.35, 0.3, 0.3, 0.5)
			if i == flash:
				mod = Color(1.6, 1.6, 1.6)
			draw_rect(r.grow(2), Color(0.55, 0.42, 0.25), false, 2.0)
			draw_texture_rect(tex, r, false, mod)
		else:
			_ellipse(c + Vector2(0, s * 1.05), s * 0.7, s * 0.15, Color(0, 0, 0, 0.45))
		match String(m["shape"]) if tex == null else "none":
			"none":
				pass
			"blob":
				_blob(c, s, col)
			"beast":
				_beast(c, s, col)
			"flyer":
				_flyer(c, s, col)
			"spider":
				_spider(c, s, col)
			"ghost":
				_ghost(c, s, col)
			_:
				_humanoid(c, s, col)
		if compact:
			continue
		var tcol := Color(0, 0, 0) if m["alive"] else Color(0.35, 0.35, 0.35)
		var name_txt := "%d. %s" % [i + 1, Game.monster_group_name(m) if bool(m.get("fogged", false)) else String(m.get("shown", m["name"]))]
		draw_string(font, Vector2(cx - slot / 2, size.y - 30), name_txt,
			HORIZONTAL_ALIGNMENT_CENTER, slot, 16, tcol)
		var bw := minf(slot * 0.7, 140.0)
		var bar := Rect2(cx - bw / 2, size.y - 20, bw, 8)
		draw_rect(bar, Color(0.15, 0.05, 0.05))
		if m["alive"]:
			var frac := float(m["hp"]) / maxf(1.0, float(m["max_hp"]))
			draw_rect(Rect2(bar.position, Vector2(bw * frac, 8)), Color(0.8, 0.2, 0.15))
		else:
			draw_string(font, Vector2(cx - slot / 2, c.y), Lang.t("besejret"),
				HORIZONTAL_ALIGNMENT_CENTER, slot, 18, Color(0.5, 0.0, 0.0))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)


func _eyes(c: Vector2, spread: float, r: float, col: Color, alpha: float) -> void:
	draw_circle(c + Vector2(-spread, 0), r, Color(col.r, col.g, col.b, alpha))
	draw_circle(c + Vector2(spread, 0), r, Color(col.r, col.g, col.b, alpha))


func _humanoid(c: Vector2, s: float, col: Color) -> void:
	var dark := col.darkened(0.3)
	draw_line(c + Vector2(-s * 0.15, s * 0.5), c + Vector2(-s * 0.25, s * 1.0), dark, s * 0.16)
	draw_line(c + Vector2(s * 0.15, s * 0.5), c + Vector2(s * 0.25, s * 1.0), dark, s * 0.16)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.38, -s * 0.3), c + Vector2(s * 0.38, -s * 0.3),
		c + Vector2(s * 0.26, s * 0.58), c + Vector2(-s * 0.26, s * 0.58)]), col)
	draw_line(c + Vector2(-s * 0.36, -s * 0.25), c + Vector2(-s * 0.58, s * 0.35), col, s * 0.13)
	draw_line(c + Vector2(s * 0.36, -s * 0.25), c + Vector2(s * 0.58, s * 0.35), col, s * 0.13)
	draw_line(c + Vector2(s * 0.58, s * 0.38), c + Vector2(s * 0.8, -s * 0.45),
		Color(0.7, 0.7, 0.72, col.a), s * 0.06)
	draw_circle(c + Vector2(0, -s * 0.55), s * 0.24, col.lightened(0.08))
	_eyes(c + Vector2(0, -s * 0.58), s * 0.09, s * 0.04, Color(1, 0.2, 0.1), col.a)


func _beast(c: Vector2, s: float, col: Color) -> void:
	var dark := col.darkened(0.35)
	for lx in [-0.4, -0.15, 0.2, 0.42]:
		draw_line(c + Vector2(s * lx, s * 0.35), c + Vector2(s * lx, s * 0.95), dark, s * 0.11)
	draw_line(c + Vector2(-s * 0.55, s * 0.1), c + Vector2(-s * 0.95, -s * 0.2), dark, s * 0.07)
	_ellipse(c + Vector2(0, s * 0.18), s * 0.62, s * 0.36, col)
	var head := c + Vector2(s * 0.6, -s * 0.1)
	draw_colored_polygon(PackedVector2Array([
		head + Vector2(-s * 0.15, -s * 0.15), head + Vector2(-s * 0.05, -s * 0.45),
		head + Vector2(s * 0.05, -s * 0.12)]), dark)
	draw_circle(head, s * 0.26, col.lightened(0.06))
	draw_circle(head + Vector2(s * 0.1, -s * 0.05), s * 0.05, Color(1, 0.85, 0.1, col.a))
	draw_line(head + Vector2(s * 0.12, s * 0.12), head + Vector2(s * 0.28, s * 0.1),
		Color(1, 1, 1, col.a), s * 0.04)


func _blob(c: Vector2, s: float, col: Color) -> void:
	_ellipse(c + Vector2(0, s * 0.4), s * 0.7, s * 0.55, col)
	_ellipse(c + Vector2(-s * 0.2, s * 0.15), s * 0.2, s * 0.12, Color(1, 1, 1, 0.25 * col.a))
	_eyes(c + Vector2(0, s * 0.3), s * 0.2, s * 0.11, Color(1, 1, 1), col.a)
	_eyes(c + Vector2(0, s * 0.32), s * 0.2, s * 0.05, Color(0, 0, 0), col.a)


func _flyer(c: Vector2, s: float, col: Color) -> void:
	var dark := col.darkened(0.25)
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(side * s * 0.15, -s * 0.1), c + Vector2(side * s * 1.05, -s * 0.55),
			c + Vector2(side * s * 0.85, s * 0.0), c + Vector2(side * s * 0.95, s * 0.3),
			c + Vector2(side * s * 0.55, s * 0.12), c + Vector2(side * s * 0.2, s * 0.3)]), dark)
	_ellipse(c + Vector2(0, s * 0.05), s * 0.24, s * 0.38, col)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-s * 0.16, -s * 0.25), c + Vector2(-s * 0.1, -s * 0.5),
		c + Vector2(-s * 0.02, -s * 0.28)]), col)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(s * 0.16, -s * 0.25), c + Vector2(s * 0.1, -s * 0.5),
		c + Vector2(s * 0.02, -s * 0.28)]), col)
	_eyes(c + Vector2(0, -s * 0.12), s * 0.08, s * 0.05, Color(1, 0.15, 0.1), col.a)


func _spider(c: Vector2, s: float, col: Color) -> void:
	var dark := col.lightened(0.15)
	for i in 4:
		for side in [-1.0, 1.0]:
			var start := c + Vector2(side * s * 0.15, -s * 0.15 + i * s * 0.12)
			var knee := c + Vector2(side * s * 0.75, -s * 0.5 + i * s * 0.22)
			var foot := c + Vector2(side * s * 1.0, s * 0.45 + i * s * 0.12)
			draw_line(start, knee, dark, s * 0.06)
			draw_line(knee, foot, dark, s * 0.05)
	_ellipse(c + Vector2(0, s * 0.3), s * 0.42, s * 0.38, col)
	draw_circle(c + Vector2(0, -s * 0.18), s * 0.22, col)
	for i in 4:
		draw_circle(c + Vector2(-s * 0.12 + i * s * 0.08, -s * 0.22 - (i % 2) * s * 0.05),
			s * 0.035, Color(1, 0.2, 0.2, col.a))


func _ghost(c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 15:
		var a := PI + PI * i / 14.0
		pts.append(c + Vector2(cos(a) * s * 0.55, sin(a) * s * 0.6 - s * 0.05))
	var waves := 5
	for i in range(waves * 2 + 1):
		var x := s * 0.55 - (s * 1.1) * i / (waves * 2)
		var y := s * 0.85 + (s * 0.12 if i % 2 == 0 else -s * 0.05)
		pts.append(c + Vector2(x, y))
	var g := Color(col.r, col.g, col.b, col.a * 0.8)
	draw_colored_polygon(pts, g)
	draw_line(c + Vector2(-s * 0.5, s * 0.1), c + Vector2(-s * 0.9, s * 0.35), g, s * 0.12)
	draw_line(c + Vector2(s * 0.5, s * 0.1), c + Vector2(s * 0.9, s * 0.35), g, s * 0.12)
	_ellipse(c + Vector2(-s * 0.18, -s * 0.2), s * 0.1, s * 0.14, Color(0, 0, 0, col.a))
	_ellipse(c + Vector2(s * 0.18, -s * 0.2), s * 0.1, s * 0.14, Color(0, 0, 0, col.a))
	_ellipse(c + Vector2(0, s * 0.15), s * 0.12, s * 0.08, Color(0, 0, 0, col.a))
	_eyes(c + Vector2(0, -s * 0.2), s * 0.18, s * 0.035, Color(1, 0.3, 0.2), col.a)

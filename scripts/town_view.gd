extends Control
## Draws a town at night as background. Everything is drawn in code.

var night_tint := Color(1, 1, 1)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var strips := 48
	for i in strips:
		var t := float(i) / strips
		var col := Color(0.04, 0.04, 0.12).lerp(Color(0.33, 0.17, 0.22), t)
		draw_rect(Rect2(0, h * t * 0.85, w, h * 0.85 / strips + 1), col * night_tint)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 140:
		var p := Vector2(rng.randf() * w, rng.randf() * h * 0.55)
		var a := rng.randf_range(0.3, 1.0)
		draw_circle(p, rng.randf_range(0.6, 1.6), Color(1, 1, 0.9, a))

	var moon := Vector2(w * 0.8, h * 0.18)
	draw_circle(moon, 46, Color(0.95, 0.92, 0.8))
	draw_circle(moon + Vector2(16, -8), 42, Color(0.06, 0.05, 0.14))

	# Distant mountains
	var hills := PackedVector2Array([Vector2(0, h * 0.62)])
	var x := 0.0
	while x < w + 80:
		hills.append(Vector2(x, h * 0.62 - rng.randf_range(20, 110)))
		x += rng.randf_range(60, 140)
	hills.append(Vector2(w, h * 0.62))
	hills.append(Vector2(w, h))
	hills.append(Vector2(0, h))
	draw_colored_polygon(hills, Color(0.09, 0.07, 0.11))

	# Houses
	x = -20.0
	while x < w:
		var bw := rng.randf_range(80, 170)
		var bh := rng.randf_range(110, 260)
		var base := h * 0.86
		var body := Color(0.07, 0.055, 0.05).lerp(Color(0.13, 0.1, 0.09), rng.randf())
		draw_rect(Rect2(x, base - bh, bw, bh), body)
		var roof := PackedVector2Array([
			Vector2(x - 8, base - bh), Vector2(x + bw * 0.5, base - bh - rng.randf_range(30, 70)),
			Vector2(x + bw + 8, base - bh)])
		draw_colored_polygon(roof, Color(0.05, 0.035, 0.035))
		var rows := int(bh / 46)
		var cols := int(bw / 40)
		for r in rows:
			for c in cols:
				if rng.randf() < 0.45:
					var wr := Rect2(x + 12 + c * 40, base - bh + 18 + r * 46, 16, 22)
					draw_rect(wr, Color(1.0, 0.75, 0.35, rng.randf_range(0.6, 1.0)))
		x += bw + rng.randf_range(4, 30)

	draw_rect(Rect2(0, h * 0.86, w, h * 0.14), Color(0.08, 0.06, 0.045))
	draw_rect(Rect2(0, h * 0.86, w, 3), Color(0.2, 0.15, 0.1))

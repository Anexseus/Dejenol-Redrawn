class_name PadBar
extends Control
## The card's bars (HP, MP, XP) with ChatGPT's brass frame and leather groove (card_bar_*.png).
## The frame is drawn in three parts, scaled by height, so the ends are not squeezed when the bar
## is stretched in width. The fill is put in the groove's opening and cut off at `frac`.

var frame: Texture2D
var fill: Texture2D
var frac := 0.0
var fill_mod := Color.WHITE
## The frame's edge in the picture's pixels: the ends (that are not stretched) and the groove's opening.
var end_px := 24.0
var open_l := 12.0
var open_r := 12.0
var open_t := 8.0
var open_b := 8.0


## Big bar (HP/MP) or low (XP). null if the pictures are missing.
static func make(kind: String, f: float, xp: bool = false) -> PadBar:
	var fr := PadHud.tex("card_bar_xp_frame" if xp else "card_bar_frame")
	var fl := PadHud.tex("card_fill_" + kind)
	if fr == null or fl == null:
		return null
	var b := PadBar.new()
	b.frame = fr
	b.fill = fl
	b.frac = clampf(f, 0.0, 1.0)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if xp:
		b.end_px = 16.0
		b.open_l = 10.0
		b.open_r = 9.0
		b.open_t = 6.0
		b.open_b = 6.5
		b.custom_minimum_size.y = 9
	else:
		b.custom_minimum_size.y = 20
	return b


func _draw() -> void:
	var tw := float(frame.get_width())
	var th := float(frame.get_height())
	var s := size.y / th
	var e := minf(end_px * s, size.x * 0.5)
	var ew := e / s
	# The frame: left end, middle (stretched), right end.
	draw_texture_rect_region(frame, Rect2(0, 0, e, size.y), Rect2(0, 0, ew, th))
	draw_texture_rect_region(frame, Rect2(e, 0, size.x - 2.0 * e, size.y), Rect2(ew, 0, tw - 2.0 * ew, th))
	draw_texture_rect_region(frame, Rect2(size.x - e, 0, e, size.y), Rect2(tw - ew, 0, ew, th))
	# The fill in the opening, cut off at frac.
	if frac <= 0.0:
		return
	var x0 := open_l * s
	var x1 := size.x - open_r * s
	var w := (x1 - x0) * frac
	var fw := float(fill.get_width())
	draw_texture_rect_region(fill, Rect2(x0, open_t * s, w, size.y - (open_t + open_b) * s),
		Rect2(0, 0, fw * frac, fill.get_height()), fill_mod)

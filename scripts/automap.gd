extends Control
## Map of the parts of the level the party has seen, with thin walls and doors.

var dungeon: Node
## The squares that were explored when the map was last redrawn from scratch (medPlotMaze).
## They are drawn as one black square; squares found since are drawn as a small black square with grey around
## (the running drawing, FRMAUTOM.BAS:232), until the map is redrawn: when you go down into
## the dungeon again, change level or right-click the map.
var plotted := {}
var plotted_level := -1
## The big map: a given level (0 = the one you stand on) and a fixed square size (0 = fit).
var show_depth := 0
var cell := 0.0
## The zoomed minimap: about this many squares across, centred on the party (0 = the whole level).
var view_squares := 0
## Double-clicking the small map opens the big one (the original's frmAutoMap, large version).
var on_double: Callable
## Left-click on a square (the big map): menu with Walk here, note and Seer marker.
var on_cell: Callable
## Controller layout: dark parchment, warm walls and the KortUI marks (stairs, chests, arrow).
var pad_style := false
var _pad_tex := {}


func _ptex(n: String) -> Texture2D:
	if not _pad_tex.has(n):
		_pad_tex[n] = PadHud.tex(n)
	return _pad_tex[n]
var _other := {}
const MARGIN := 26.0


func _depth() -> int:
	return show_depth if show_depth > 0 else Game.depth


func _level() -> Dictionary:
	var d := _depth()
	if d == Game.depth and dungeon != null:
		return dungeon.get("level")
	if not _other.has(d):
		_other[d] = Levels.get_level(d, DB.MAPS, Game.level_seed(d), DB.MAX_DEPTH)
	return _other[d]


func _ready() -> void:
	clip_contents = true
	custom_minimum_size = Vector2(270, 270)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = ""   # no popup: the mouse shows the coordinates instead


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover(_cell_at((event as InputEventMouseMotion).position))
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		# Right-clicking the Seer's marker removes it; otherwise the map is redrawn (like the original).
		var at := _cell_at(mb.position)
		if at.x >= 0 and at == Game.seer_mark_on(_depth()):
			Game.clear_seer_mark()
			queue_redraw()
			if dungeon != null and dungeon.has_method("_redraw_maps"):
				dungeon.call("_redraw_maps")
		else:
			replot()
		accept_event()
	elif mb != null and mb.pressed and not mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT \
			and on_cell.is_valid():
		var at2 := _cell_at(mb.position)
		if at2.x >= 0:
			accept_event()
			on_cell.call(_depth(), at2, get_global_transform() * mb.position)
	elif mb != null and mb.pressed and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT \
			and on_double.is_valid():
		accept_event()
		on_double.call()


## Redraw the level: everything explored turns fully black.
func replot() -> void:
	plotted = Game.explored_for(_depth()).duplicate()
	plotted_level = _depth()
	queue_redraw()


func _draw() -> void:
	_draw_map()
	if cross.x >= 0:
		_draw_cross()
	else:
		_draw_hover()


## The controller's crosshair on the big map: a square (-1,-1 = hidden).
var cross := Vector2i(-1, -1)


func set_cross(c: Vector2i) -> void:
	if c != cross:
		cross = c
		queue_redraw()


## The part of the map that can be seen right now (the big map lies in a ScrollContainer).
func _seen_rect() -> Rect2:
	var sc := get_parent() as ScrollContainer
	var all := Rect2(Vector2.ZERO, size)
	return all if sc == null else all.intersection(Rect2(-position, sc.size))


func _draw_cross() -> void:
	if _grid.is_empty():
		return
	var cs := float(_grid["cs"])
	var r := Rect2((_grid["origin"] as Vector2) + Vector2(cross) * cs, Vector2(cs, cs))
	var m := r.get_center()
	var seen := _seen_rect()
	var gold := Color(1, 0.85, 0.1)
	# Four arms from the edge of the view to the square, so the square itself stays clear.
	for arm in [[Vector2(seen.position.x, m.y), Vector2(r.position.x, m.y)], [Vector2(r.end.x, m.y), Vector2(seen.end.x, m.y)],
			[Vector2(m.x, seen.position.y), Vector2(m.x, r.position.y)], [Vector2(m.x, r.end.y), Vector2(m.x, seen.end.y)]]:
		if (arm[1] - arm[0]).x + (arm[1] - arm[0]).y > 0.0:
			draw_line(arm[0], arm[1], Color(gold, 0.45), 1.5)
	draw_rect(r.grow(2.0), Color(0, 0, 0, 0.8), false, 5.0)
	draw_rect(r.grow(2.0), gold, false, 2.5)
	_info_box(cross, 18, seen)


## Mouse over the map: the square's coordinates (like the Dungeon window's line: x,y,level) in a small
## box next to the square.
var _hover := Vector2i(-1, -1)
var _grid := {}   # origin, cs, w, h from the last drawing


func _cell_at(at: Vector2) -> Vector2i:
	if _grid.is_empty():
		return Vector2i(-1, -1)
	var q: Vector2 = (at - Vector2(_grid["origin"])) / float(_grid["cs"])
	var c := Vector2i(floori(q.x), floori(q.y))
	if c.x < 0 or c.y < 0 or c.x >= int(_grid["w"]) or c.y >= int(_grid["h"]):
		return Vector2i(-1, -1)
	return c


func coord_text(c: Vector2i) -> String:
	var L: Dictionary = _level()
	if L.get("mordor", false):
		return "%d,%d,%d" % [c.x + 1, int(L["h"]) - c.y, _depth()]
	return "%d,%d,%d" % [c.x, c.y, _depth()]


func _draw_hover() -> void:
	if _hover.x < 0 or _grid.is_empty():
		return
	var cs := float(_grid["cs"])
	var o: Vector2 = _grid["origin"]
	draw_rect(Rect2(o + Vector2(_hover) * cs, Vector2(cs, cs)), Color(1, 0.85, 0.1), false, maxf(1.0, cs * 0.12))
	_info_box(_hover, 13, Rect2(Vector2.ZERO, size))


## The coordinates of square `c` and what the party knows about it, in a small box next to the square but inside `area`.
func _info_box(c: Vector2i, fs: int, area: Rect2) -> void:
	var font := get_theme_default_font()
	var cs := float(_grid["cs"])
	var o: Vector2 = _grid["origin"]
	var lines: Array = [coord_text(c)]
	lines.append_array(describe(c))
	var lh := font.get_height(fs)
	var tw := 0.0
	for t in lines:
		tw = maxf(tw, font.get_string_size(String(t), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	# Next to the square (the big map can be scrolled, so a fixed corner may be hidden).
	var bs := Vector2(tw + 8, lh * lines.size() + 4)
	var pos := o + (Vector2(c) + Vector2(1, 1)) * cs + Vector2(4, 2)
	if pos.x + bs.x > area.end.x - 2:
		pos.x = o.x + c.x * cs - bs.x - 4
	if pos.y + bs.y > area.end.y - 2:
		pos.y = o.y + c.y * cs - bs.y - 2
	pos.x = maxf(pos.x, area.position.x + 2.0)
	pos.y = maxf(pos.y, area.position.y + 2.0)
	var box := Rect2(pos, bs)
	draw_rect(box, Color(0, 0, 0, 0.8))
	for i in lines.size():
		draw_string(font, box.position + Vector2(4, 2 + font.get_ascent(fs) + i * lh), String(lines[i]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.85, 0.1) if i == 0 else Color(1, 1, 1))


static func _tr(en: String, da: String) -> String:
	return da if Lang.lang() == "da" else en


## Square types the mouse can show (only what the map itself shows: explored squares and what perception
## has worked out).
const FEATURE_NAMES := [
	[Levels.STAIRS_UP, "Stairs up", "Trappe op"], [Levels.STAIRS_DOWN, "Stairs down", "Trappe ned"],
	[Levels.PIT, "Pit", "Grube"], [Levels.CHUTE, "Chute", "Faldskakt"],
	[Levels.WATER, "Water", "Vand"], [Levels.QUICKSAND, "Quicksand", "Kviksand"],
	[Levels.FOG, "Fog", "Tåge"], [Levels.TELEPORT, "Teleporter", "Teleporter"],
	[Levels.SPINNER, "Rotator", "Drejeskive"], [Levels.ANTI_MAGIC, "Anti-magic", "Antimagi"],
	[Levels.EXTINGUISH, "Extinguisher (light goes out)", "Slukker lyset"],
	[Levels.STUD, "Stud", "Stud"], [Levels.ROCK, "Rock", "Klippe"],
	[Levels.FACE_N, "Faces you north", "Vender dig mod nord"], [Levels.FACE_E, "Faces you east", "Vender dig mod øst"],
	[Levels.FACE_S, "Faces you south", "Vender dig mod syd"], [Levels.FACE_W, "Faces you west", "Vender dig mod vest"]]


## What does the party know about the square? One line per thing (empty = nothing special or unknown).
func describe(c: Vector2i) -> Array:
	var out: Array = []
	var L: Dictionary = _level()
	if L.is_empty():
		return out
	var d0 := _depth()
	var ex: Dictionary = Game.explored_for(d0)
	var k := Levels.key(c)
	var seen := ex.has(k)
	var v := Levels.flags(L, c) & (Game.noted_features(d0, c) | (Game.MAP_FEATURES if seen else 0))
	if seen and (L["up"] as Array).has(c):
		v |= Levels.STAIRS_UP
	if seen and (L["down"] as Array).has(c):
		v |= Levels.STAIRS_DOWN
	for f in FEATURE_NAMES:
		if v & int(f[0]):
			out.append(_tr(f[1], f[2]))
	if seen and not Game.chest_at(d0, c).is_empty():
		out.append(_tr("Chest", "Kiste"))
	var boss: Vector2i = L.get("boss", Vector2i(-1, -1))
	if d0 == Game.depth and seen and c == boss and not Game.boss_dead and Display.boss:
		out.append(_tr("Something big lives here", "Her bor noget stort"))
	if c == Game.seer_mark_on(d0):
		out.append(_tr("The Seer's place", "Seerens sted") if pad_style \
			else _tr("The Seer's place (right-click to remove)", "Seerens sted (højreklik fjerner det)"))
	var note := Game.map_note(d0, c)
	if note != "":
		out.append("\"" + note + "\"")
	if out.is_empty() and not seen:
		out.append(_tr("Unexplored", "Ikke udforsket"))
	return out


func _set_hover(c: Vector2i) -> void:
	if c != _hover:
		_hover = c
		queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_set_hover(Vector2i(-1, -1))


func _draw_map() -> void:
	# Like the original: the unknown is grey, the explored black, the walls white.
	var parch := _ptex("map_parchment") if pad_style else null
	if parch != null:
		draw_texture_rect(parch, Rect2(Vector2.ZERO, size), true, Color(0.75, 0.68, 0.6))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.5, 0.5, 0.5))
	if dungeon == null:
		return
	var L: Dictionary = _level()
	if L.is_empty():
		return
	var d0 := _depth()
	var here := d0 == Game.depth
	var w := int(L["w"])
	var h := int(L["h"])
	var cs := minf(size.x / w, size.y / h)
	var origin := (size - Vector2(cs * w, cs * h)) / 2.0
	if cell > 0.0:
		cs = cell
		origin = Vector2(MARGIN, MARGIN)
		var want := Vector2(cs * w, cs * h) + Vector2(MARGIN, MARGIN) * 2.0
		if custom_minimum_size != want:
			custom_minimum_size = want
		_numbers(w, h, cs, origin)
	elif view_squares > 0 and view_squares < maxi(w, h) and not _lost():
		# Zoomed in: the party in the middle, but no empty space outside the edge of the level.
		# Lost: the whole level, so the map does not give away where you stand.
		cs = maxf(cs, minf(size.x, size.y) / view_squares)
		var whole := Vector2(w, h) * cs
		var mid := size / 2.0 - (Vector2(Game.pos) + Vector2(0.5, 0.5)) * cs
		for i in 2:
			origin[i] = (size[i] - whole[i]) / 2.0 if whole[i] <= size[i] else clampf(mid[i], size[i] - whole[i], 0.0)
		origin = origin.round()
	_grid = {"origin": origin, "cs": cs, "w": w, "h": h}
	if plotted_level != d0:
		plotted = Game.explored_for(d0).duplicate()
		plotted_level = d0
	var ex: Dictionary = Game.explored_for(d0)
	var wall_col := Color(0.96, 0.84, 0.6) if pad_style else Color(1, 1, 1)
	var door_col := wall_col
	var lw := maxf(1.0, cs * 0.14)

	for y in h:
		for x in w:
			var p := Vector2i(x, y)
			if not ex.has(Levels.key(p)):
				# A square perception has looked into only shows what was worked out.
				if Game.noted_features(d0, p) != 0:
					_feature(L, p, origin + Vector2(x, y) * cs, cs)
				continue
			var tl := origin + Vector2(x, y) * cs
			var known = ex[Levels.key(p)]
			var fogged := typeof(known) != TYPE_BOOL
			var fill := Color(0.18, 0.18, 0.18) if fogged else Color(0, 0, 0)
			if pad_style:
				fill = Color(0.2, 0.13, 0.08) if fogged else Color(0.07, 0.04, 0.025)
			if plotted.has(Levels.key(p)):
				draw_rect(Rect2(tl, Vector2(cs, cs)).grow(0.5), fill)
			else:
				draw_rect(Rect2(tl, Vector2(cs, cs)).grow(-cs * 4.0 / 15.0), fill)
			_feature(L, p, tl, cs)
			if (L["up"] as Array).has(p) or (L["down"] as Array).has(p):
				_stairs_icon(p, tl, cs, (L["up"] as Array).has(p))
			for d in 4:
				var e := Levels.edge(L, p, d)
				if e == Levels.Edge.OPEN:
					continue
				# Fog: only the walls you have felt or found.
				if fogged and not (int(known) & (1 << d)):
					continue
				var a: Vector2
				var b: Vector2
				match d:
					0:
						a = tl
						b = tl + Vector2(cs, 0)
					1:
						a = tl + Vector2(cs, 0)
						b = tl + Vector2(cs, cs)
					2:
						a = tl + Vector2(0, cs)
						b = tl + Vector2(cs, cs)
					3:
						a = tl
						b = tl + Vector2(0, cs)
				var found_secret := e == Levels.Edge.SECRET and ex.has("s%d,%d,%d" % [x, y, d])
				if e == Levels.Edge.DOOR or found_secret:
					var mid := (a + b) / 2.0
					var half := (b - a) * 0.3
					draw_line(a, mid - half, wall_col, lw)
					draw_line(mid + half, b, wall_col, lw)
					# Doors: an opening in the wall with small cross lines, like in the original.
					var inward := (tl + Vector2(cs, cs) / 2.0 - mid).normalized() * cs * 0.18
					var dc := Color(0.95, 0.8, 0.2) if found_secret else door_col
					draw_line(mid - half, mid - half + inward, dc, lw)
					draw_line(mid + half, mid + half + inward, dc, lw)
				else:
					draw_line(a, b, wall_col, lw)

	var stairs_art := pad_style and _ptex("map_stairs_up") != null
	if _atlas() == null and not stairs_art:
		var marks := [[L["up"], Color(0.4, 0.9, 0.4)], [L["down"], Color(0.95, 0.35, 0.3)]]
		for pair in marks:
			for p in pair[0]:
				var cp: Vector2i = p
				if ex.has(Levels.key(cp)):
					draw_rect(Rect2(origin + Vector2(cp) * cs, Vector2(cs, cs)).grow(-cs * 0.2), pair[1])
	var boss: Vector2i = L["boss"]
	if here and boss.x >= 0 and not Game.boss_dead and Display.boss and ex.has(Levels.key(boss)):
		draw_rect(Rect2(origin + Vector2(boss) * cs, Vector2(cs, cs)).grow(-cs * 0.2), Color(0.8, 0.2, 0.9))
	var prefix := "%d:" % d0
	Game.prune_chests()
	for k in Game.chests.keys():
		if String(k).begins_with(prefix):
			var xy := String(k).substr(prefix.length()).split(",")
			var cp := Vector2i(int(xy[0]), int(xy[1]))
			# Only chests on squares this character has seen.
			if not ex.has(Levels.key(cp)):
				continue
			var chest := _ptex("map_chest") if pad_style else null
			if chest != null:
				draw_texture_rect(chest, Rect2(origin + Vector2(cp) * cs, Vector2(cs, cs)).grow(-cs * 0.08), false)
			else:
				draw_circle(origin + (Vector2(cp) + Vector2(0.5, 0.5)) * cs, cs * 0.28, Color(0.85, 0.6, 0.1))

	_draw_marks(d0, origin, cs)

	# Lost (for example after a rotator): the original draws no arrow (medDrawCursor), so the map
	# does not give away where you stand or which way you face.
	if not here or _lost():
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1), false, 2.0)
		return
	var frame_col := Color(0.79, 0.64, 0.35) if pad_style else Color(1, 1, 1)
	var pl := _ptex("map_player") if pad_style else null
	if pl != null:
		var c0 := origin + (Vector2(Game.pos) + Vector2(0.5, 0.5)) * cs
		draw_set_transform(c0, Game.facing * PI / 2.0, Vector2.ONE)
		draw_texture_rect(pl, Rect2(-Vector2(cs, cs) * 0.5, Vector2(cs, cs)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(Vector2.ZERO, size), frame_col, false, 2.0)
		return
	# The original's magenta arrow (PICS cells 23-26: up, right, down, left).
	var ct := _cursor_tex(Game.facing)
	if ct != null:
		var cr := Rect2(origin + Vector2(Game.pos) * cs, Vector2(cs, cs))
		# Black behind the arrow like in the original, but only inside the square, so the walls at the edge show.
		draw_rect(cr.grow(-cs * 0.14), Color.BLACK)
		draw_texture_rect(ct, cr, false)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1), false, 2.0)
		return
	var center := origin + (Vector2(Game.pos) + Vector2(0.5, 0.5)) * cs
	var dv := Vector2(Game.DIRS[Game.facing])
	var perp := Vector2(-dv.y, dv.x)
	draw_colored_polygon(PackedVector2Array([
		center + dv * cs * 0.45,
		center - dv * cs * 0.3 + perp * cs * 0.32,
		center - dv * cs * 0.3 - perp * cs * 0.32]), Color(1, 0, 1))
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1), false, 2.0)



## Lost (after a rotator, for example): the map must not show where the party stands.
func _lost() -> bool:
	return not Game.party.is_empty() and Game.is_lost(Game.lost_leader())


## The Seer's marker (a green ring with a cross) and the player's notes (a yellow triangle in the corner).
func _draw_marks(d0: int, origin: Vector2, cs: float) -> void:
	var lv = Game.map_notes.get(str(d0), {})
	if typeof(lv) == TYPE_DICTIONARY:
		for key in lv:
			var xy := String(key).split(",")
			if xy.size() != 2:
				continue
			var tl := origin + Vector2(int(xy[0]), int(xy[1])) * cs
			draw_colored_polygon(PackedVector2Array([tl + Vector2(cs * 0.45, 0), tl + Vector2(cs, 0),
				tl + Vector2(cs, cs * 0.55)]), Color(1.0, 0.85, 0.1))
	var sm := Game.seer_mark_on(d0)
	if sm.x >= 0:
		var c := origin + (Vector2(sm) + Vector2(0.5, 0.5)) * cs
		var r := maxf(cs * 0.42, 4.0)
		var lw := maxf(1.5, cs * 0.12)
		draw_arc(c, r, 0, TAU, 24, Color(0, 0, 0), lw + 2.0)
		draw_arc(c, r, 0, TAU, 24, Color(0.2, 1.0, 0.4), lw)
		draw_line(c - Vector2(r, 0) * 0.6, c + Vector2(r, 0) * 0.6, Color(0.2, 1.0, 0.4), lw)
		draw_line(c - Vector2(0, r) * 0.6, c + Vector2(0, r) * 0.6, Color(0.2, 1.0, 0.4), lw)


## The big map has row and column numbers along the edge, like the original's.
func _numbers(w: int, h: int, cs: float, origin: Vector2) -> void:
	var font := get_theme_default_font()
	var fs := 11
	var col := Color(1, 1, 1)
	for x in w:
		if x % 5 == 0 or cs >= 22.0:
			var t := str(x)
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(origin.x + (x + 0.5) * cs - tw / 2.0, origin.y - 8), t,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	for y in h:
		if y % 5 == 0 or cs >= 22.0:
			var t := str(y)
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(origin.x - 6 - tw, origin.y + (y + 0.5) * cs + 4), t,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Special squares are shown with a small coloured mark (like the original's automap icons).
const FEATURES := [[Levels.WATER, Color(0.2, 0.4, 0.95)], [Levels.PIT, Color(0, 0, 0)],
	[Levels.QUICKSAND, Color(0.75, 0.62, 0.3)], [Levels.TELEPORT, Color(0.85, 0.2, 0.85)],
	[Levels.SPINNER, Color(0.2, 0.85, 0.85)], [Levels.CHUTE, Color(0.9, 0.15, 0.1)],
	[Levels.ANTI_MAGIC, Color(0.55, 0.3, 0.75)], [Levels.EXTINGUISH, Color(0.35, 0.15, 0.45)],
	[Levels.STUD, Color(0.95, 0.55, 0.1)]]


## The original's automap icons (MG11.DLL "PICS"): cell n is the square's bit n, for example 12 stairs up,
## 13 stairs down, 14 teleporter, 15 water, 16 quicksand, 17 rotator, 20 fog, 21 chute.
func _atlas() -> Texture2D:
	return MordorPics.ui_texture("automap")


## The arrow without its black background, so the walls around the square still show.
static var _cursors := {}


func _cursor_tex(f: int) -> Texture2D:
	if _cursors.has(f):
		return _cursors[f]
	var img := MordorPics.ui_image("automap")
	if img == null:
		return null
	var c := img.get_region(Rect2i((23 + f) * 15, 0, 15, 15))
	c.convert(Image.FORMAT_RGBA8)
	for y in c.get_height():
		for x in c.get_width():
			var px := c.get_pixel(x, y)
			if px.r + px.g + px.b < 0.15:
				c.set_pixel(x, y, Color(0, 0, 0, 0))
	var t := ImageTexture.create_from_image(c)
	_cursors[f] = t
	return t


func _cell(n: int, tl: Vector2, cs: float) -> void:
	var at := _atlas()
	if at == null:
		return
	draw_texture_rect_region(at, Rect2(tl, Vector2(cs, cs)), Rect2(n * 15, 0, 15, 15))


func _stairs_icon(p: Vector2i, tl: Vector2, cs: float, up: bool) -> void:
	var st := _ptex("map_stairs_up" if up else "map_stairs_down") if pad_style else null
	if st != null:
		draw_texture_rect(st, Rect2(tl, Vector2(cs, cs)).grow(-cs * 0.06), false)
		return
	if _atlas() != null:
		_cell(12 if up else 13, tl, cs)


func _feature(L: Dictionary, p: Vector2i, tl: Vector2, cs: float) -> void:
	# Only what the automap itself writes down, and what perception has worked out (MapRecord).
	var v := Levels.flags(L, p) & (Game.MAP_FEATURES | Game.noted_features(_depth(), p))
	if _atlas() != null:
		for bit in range(6, 23):
			if bit == 12 or bit == 13:
				continue
			if v & (1 << bit):
				_cell(bit, tl, cs)
		return
	for f in FEATURES:
		if v & int(f[0]):
			draw_rect(Rect2(tl + Vector2(cs, cs) * 0.25, Vector2(cs, cs) * 0.5), f[1])
			return

extends Control
## Kort over de dele af niveauet, gruppen har set – med tynde vægge og døre.

var dungeon: Node
## Felterne, der var udforsket, da kortet sidst blev tegnet helt forfra (medPlotMaze).
## De tegnes som ét sort felt; felter fundet siden tegnes som en lille sort firkant med gråt om
## (den løbende tegning, FRMAUTOM.BAS:232), indtil kortet tegnes forfra: når man kommer ned i
## dybet igen, skifter niveau eller højreklikker på kortet.
var plotted := {}
var plotted_level := -1
## Det store kort: et bestemt niveau (0 = det, man står på) og en fast feltstørrelse (0 = tilpas).
var show_depth := 0
var cell := 0.0
## Dobbeltklik på det lille kort åbner det store (originalens frmAutoMap i stor udgave).
var on_double: Callable
## Venstreklik på et felt (det store kort): menu med Gå hertil, note og Seer-markør.
var on_cell: Callable
## Controller-layoutet: mørkt pergament, varme vægge og KortUI-mærkerne (trapper, kister, pil).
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
	custom_minimum_size = Vector2(270, 270)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = ""   # ingen popup: musen viser koordinaterne i stedet


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover(_cell_at((event as InputEventMouseMotion).position))
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		# Højreklik på Seerens markør fjerner den; ellers tegnes kortet forfra (som originalen).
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


## Tegn niveauet forfra: alt udforsket bliver helt sort.
func replot() -> void:
	plotted = Game.explored_for(_depth()).duplicate()
	plotted_level = _depth()
	queue_redraw()


func _draw() -> void:
	_draw_map()
	_draw_hover()


## Musen over kortet: feltets koordinater (som i Dungeon-vinduets linje: x,y,niveau) i et lille
## felt ved siden af feltet.
var _hover := Vector2i(-1, -1)
var _grid := {}   # origin, cs, w, h fra sidste tegning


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
	var font := get_theme_default_font()
	var fs := 13
	var lines: Array = [coord_text(_hover)]
	lines.append_array(describe(_hover))
	var cs := float(_grid["cs"])
	var o: Vector2 = _grid["origin"]
	draw_rect(Rect2(o + Vector2(_hover) * cs, Vector2(cs, cs)), Color(1, 0.85, 0.1), false, maxf(1.0, cs * 0.12))
	var lh := font.get_height(fs)
	var tw := 0.0
	for t in lines:
		tw = maxf(tw, font.get_string_size(String(t), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	# Ved siden af feltet (det store kort kan være rullet, så et fast hjørne kan være skjult).
	var bs := Vector2(tw + 8, lh * lines.size() + 4)
	var pos := o + (Vector2(_hover) + Vector2(1, 1)) * cs + Vector2(4, 2)
	if pos.x + bs.x > size.x - 2:
		pos.x = o.x + _hover.x * cs - bs.x - 4
	if pos.y + bs.y > size.y - 2:
		pos.y = o.y + _hover.y * cs - bs.y - 2
	pos.x = maxf(pos.x, 2.0)
	pos.y = maxf(pos.y, 2.0)
	var box := Rect2(pos, bs)
	draw_rect(box, Color(0, 0, 0, 0.8))
	for i in lines.size():
		draw_string(font, box.position + Vector2(4, 2 + font.get_ascent(fs) + i * lh), String(lines[i]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.85, 0.1) if i == 0 else Color(1, 1, 1))


static func _tr(en: String, da: String) -> String:
	return da if Lang.lang() == "da" else en


## Felttyper, som musen kan vise (kun det, kortet selv viser: udforskede felter og det, perception
## har regnet ud).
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


## Hvad ved gruppen om feltet? En linje pr. ting (tom = intet særligt eller ukendt).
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
		out.append(_tr("The Seer's place (right-click to remove)", "Seerens sted (højreklik fjerner det)"))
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
	# Som originalen: det ukendte er gråt, det udforskede sort, væggene hvide.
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
				# Et felt, perception har set ind i, viser kun det, der blev regnet ud.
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
				# Tåge: kun de vægge man har mærket eller opdaget.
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
					# Døre: en åbning i væggen med små tværstreger, som i originalen.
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
			# Kun kister på felter, denne karakter selv har set.
			if not ex.has(Levels.key(cp)):
				continue
			var chest := _ptex("map_chest") if pad_style else null
			if chest != null:
				draw_texture_rect(chest, Rect2(origin + Vector2(cp) * cs, Vector2(cs, cs)).grow(-cs * 0.08), false)
			else:
				draw_circle(origin + (Vector2(cp) + Vector2(0.5, 0.5)) * cs, cs * 0.28, Color(0.85, 0.6, 0.1))

	_draw_marks(d0, origin, cs)

	# Faret vild (fx efter en rotator): originalen tegner ingen pil (medDrawCursor), så kortet
	# ikke afslører hvor man står eller hvilken vej man vender.
	if not here or (not Game.party.is_empty() and Game.is_lost(Game.lost_leader())):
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
	# Originalens magenta pil (PICS-cellerne 23-26: op, højre, ned, venstre).
	var ct := _cursor_tex(Game.facing)
	if ct != null:
		var cr := Rect2(origin + Vector2(Game.pos) * cs, Vector2(cs, cs))
		# Sort bag pilen som i originalen, men kun inden for feltet, så væggene i kanten ses.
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



## Seerens markør (en grøn ring med kryds) og spillerens noter (en gul trekant i hjørnet).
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


## Det store kort har række- og kolonnenumre i kanten, som originalens.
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


## Særlige felter vises med en lille farvet markering (som originalens automap-ikoner).
const FEATURES := [[Levels.WATER, Color(0.2, 0.4, 0.95)], [Levels.PIT, Color(0, 0, 0)],
	[Levels.QUICKSAND, Color(0.75, 0.62, 0.3)], [Levels.TELEPORT, Color(0.85, 0.2, 0.85)],
	[Levels.SPINNER, Color(0.2, 0.85, 0.85)], [Levels.CHUTE, Color(0.9, 0.15, 0.1)],
	[Levels.ANTI_MAGIC, Color(0.55, 0.3, 0.75)], [Levels.EXTINGUISH, Color(0.35, 0.15, 0.45)],
	[Levels.STUD, Color(0.95, 0.55, 0.1)]]


## Originalens automap-ikoner (MG11.DLL "PICS"): celle n er feltets bit n, fx 12 trappe op,
## 13 trappe ned, 14 teleporter, 15 vand, 16 kviksand, 17 drejeskive, 20 tåge, 21 skakt.
func _atlas() -> Texture2D:
	return MordorPics.ui_texture("automap")


## Pilen uden sin sorte baggrund, så væggene omkring feltet stadig ses.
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
	# Kun det, automappet selv skriver ned, og det perception har regnet ud (MapRecord).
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

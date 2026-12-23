extends SceneTree
## Controller layout: the right stick zooms the minimap, one step per push, and the zoomed map follows the party.
## On the big map the left stick moves a crosshair. Game Options can exit to the main menu.
## Screenshots in /tmp/minizoom_*.png. Does not need the original data.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _axis(axis: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	await _wait(3)
func _push(x: float) -> void:
	await _axis(JOY_AXIS_RIGHT_X, x)
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
func _btn(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(6)
func _question(d: Node) -> ConfirmationDialog:
	for ch in d.get_children():
		if ch is ConfirmationDialog and ch.visible:
			return ch
	return null
func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/minizoom_%s.png" % nm)
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var Lv = load("res://scripts/levels.gd")
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Gm.new_world()
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var c: Dictionary = Gm.create_character("Aldric", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [c]
	Gm.roster = {"Aldric": c}
	Gm.depth = 1
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	for y in int(L["h"]):
		for x in int(L["w"]):
			Gm.mark_explored(1, Vector2i(x, y))
	Dp.pad_layout = "always"
	Dp.pad_guide = "always"
	Dp.minimap_view = 0
	PadS.layout_pad = true
	Gm.goto("dungeon", {})
	await _wait(40)
	var d = main.current
	var am = d.automap
	var whole := float(am._grid["cs"])
	await _shot("whole")
	await _axis(JOY_AXIS_RIGHT_X, 1.0)
	_ok(Dp.minimap_view == Dp.MINIMAP_VIEWS[1], "right zooms in one step")
	await _wait(20)
	_ok(Dp.minimap_view == Dp.MINIMAP_VIEWS[1], "holding the stick does not zoom further")
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
	await _axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _axis(JOY_AXIS_RIGHT_X, 0.8)
	_ok(Dp.minimap_view == Dp.MINIMAP_VIEWS[1], "scrolling the messages up does not zoom")
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
	await _axis(JOY_AXIS_RIGHT_Y, 0.0)
	for i in Dp.MINIMAP_VIEWS.size() + 1:
		await _push(1.0)
		await _shot("step%d" % i)
	_ok(Dp.minimap_view == 7, "stops at the closest view")
	_ok(float(am._grid["cs"]) > whole * 2.0, "the squares are bigger (%.1f -> %.1f)" % [whole, float(am._grid["cs"])])
	# Everywhere on the level the party's square is inside the map, and the map has no empty edge.
	var start: Vector2i = Gm.pos
	var inside := true
	for p in [Vector2i.ZERO, Vector2i(int(L["w"]) - 1, int(L["h"]) - 1), Vector2i(int(L["w"]) / 2, int(L["h"]) / 2)]:
		Gm.pos = p
		am.queue_redraw()
		await _wait(2)
		var cs := float(am._grid["cs"])
		var o: Vector2 = am._grid["origin"]
		inside = inside and Rect2(Vector2(-1, -1), am.size + Vector2(2, 2)).encloses(Rect2(o + Vector2(p) * cs, Vector2(cs, cs)))
		inside = inside and o.x <= 0.5 and o.y <= 0.5
	_ok(inside, "the party is always on the zoomed map")
	Gm.pos = start
	# With the big map open the right stick moves that map instead.
	d._open_big_map()
	await _wait(5)
	await _push(-1.0)
	_ok(Dp.minimap_view == 7, "the big map keeps the stick to itself")
	# The left stick: a crosshair from the party, one square per push, and no buffer wheel.
	var bm = d.big_am
	_ok(bm.cross.x < 0, "no crosshair before the stick is used")
	Gm.pos = Vector2i(2, 2)
	await _axis(JOY_AXIS_LEFT_X, 1.0)
	await _axis(JOY_AXIS_LEFT_X, 0.0)
	_ok(bm.cross.x >= 3 and bm.cross.y == 2 and d.wheel == null, "a push moves it from the party (one square; more only if the machine is slow) (%s)" % bm.cross)
	await _axis(JOY_AXIS_LEFT_Y, 1.0)
	await _axis(JOY_AXIS_LEFT_X, 1.0)
	var until := Time.get_ticks_msec() + 30000
	var far := Vector2i(int(L["w"]) - 1, int(L["h"]) - 1)
	while bm.cross != far and Time.get_ticks_msec() < until:
		await process_frame
	await _wait(10)
	_ok(bm.cross == far, "held down it runs to the corner and stops there (%s)" % bm.cross)
	var sq := Rect2(Vector2(bm._grid["origin"]) + Vector2(bm.cross) * float(bm._grid["cs"]), Vector2.ONE * float(bm._grid["cs"]))
	_ok(bm._seen_rect().encloses(sq), "the map scrolls along")
	await _shot("cross_corner")
	await _axis(JOY_AXIS_LEFT_X, 0.0)
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	bm.set_cross(L["up"][0])
	_ok(bm.describe(bm.cross).size() > 0, "the box tells what is on the square: %s" % [bm.describe(bm.cross)])
	await _shot("cross_stairs")
	await _axis(JOY_AXIS_LEFT_X, 1.0)
	d._redraw_maps()
	_ok(bm.cross.x < 0, "the crosshair goes away when the party walks")
	Gm.pos = start
	d._close_big_map()
	await _wait(10)
	_ok(d.wheel == null, "no wheel from a stick that was pushed on the map")
	await _axis(JOY_AXIS_LEFT_X, 0.0)
	await _wait(5)
	# Lost: the big map must not scroll to the party, neither when it opens nor when the party walks.
	Gm.become_lost(c)
	var scrolls := {}
	for p in [Vector2i(1, 1), far - Vector2i(1, 1)]:
		Gm.pos = p
		d._open_big_map()
		d._bm_zoom.call(2.0)
		await _wait(8)
		d._center_big_map()
		await _wait(2)
		scrolls[Vector2i(d.big_scroll.scroll_horizontal, d.big_scroll.scroll_vertical)] = true
		Gm.pos = far - p
		d._redraw_maps()
		await _wait(2)
		scrolls[Vector2i(d.big_scroll.scroll_horizontal, d.big_scroll.scroll_vertical)] = true
		d._close_big_map()
		await _wait(5)
	_ok(scrolls.size() == 1 and scrolls.keys()[0] != Vector2i.ZERO, "lost: the big map does not tell where the party is (%s)" % [scrolls.keys()])
	c["lost"] = {"l": false, "p": false, "f": false}
	Gm.pos = start
	# The zoom is kept when the dungeon is built again, and in the settings file.
	Gm.goto("dungeon", {})
	await _wait(40)
	_ok(int(main.current.automap.view_squares) == 7, "the zoom is kept on the next level")
	Dp.minimap_view = 0
	Dp._loaded = false
	Dp.load_settings()
	_ok(Dp.minimap_view == 7, "the zoom is saved")
	for i in Dp.MINIMAP_VIEWS.size() + 1:
		await _push(-1.0)
	_ok(Dp.minimap_view == 0 and is_equal_approx(float(main.current.automap._grid["cs"]), whole), "left zooms out to the whole level")
	# Menu, then Y: exit to the main menu, after a question (in a fight: only a message).
	d = main.current
	await _btn(JOY_BUTTON_START)
	await _shot("options_exit")
	_ok(paused and d._overlay() != null, "Menu opens Game Options")
	d.in_combat = true
	await _btn(JOY_BUTTON_Y)
	_ok(_question(d) == null and d._overlay() == null and not paused, "no exit in a fight")
	d.in_combat = false
	await _btn(JOY_BUTTON_START)
	await _btn(JOY_BUTTON_Y)
	var q := _question(d)
	_ok(q != null and not paused, "Y asks first")
	await _shot("exit")
	# A fight that began behind the question: yes does not lead out of it.
	d.in_combat = true
	if q != null:
		q.hide()
		q.confirmed.emit()
	await _wait(10)
	_ok(main.current == d and not Gm.party.is_empty(), "a fight began behind the question: no exit")
	d.in_combat = false
	await _btn(JOY_BUTTON_START)
	await _btn(JOY_BUTTON_Y)
	q = _question(d)
	_ok(q != null, "it can be asked again")
	if q != null:
		q.hide()
		q.confirmed.emit()
	await _wait(30)
	_ok(main.current != d and main.current.get_script().resource_path.ends_with("title.gd"), "yes goes to the main menu")
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

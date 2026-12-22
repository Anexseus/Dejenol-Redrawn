extends SceneTree
## The automap: the Seer's marker, notes, hover text and "Walk here".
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
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var MI = load("res://scripts/mordor_import.gd")
	DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	Gm.new_world()
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	d.set_process_input(false)
	# Explore a piece of the level (as if the party had walked there).
	var dist := {Gm.pos: 0}
	var q := [Gm.pos]
	var far: Vector2i = Gm.pos
	while not q.is_empty():
		var p: Vector2i = q.pop_front()
		Gm.mark_explored(1, p)
		if int(dist[p]) >= 7:
			continue
		for dir in 4:
			var n: Vector2i = p + Gm.DIRS[dir]
			if dist.has(n) or Lv.edge(L, p, dir) != Lv.Edge.OPEN:
				continue
			if Lv.flags(L, n) & d.WALK_AVOID:
				continue
			dist[n] = int(dist[p]) + 1
			q.append(n)
			if int(dist[n]) > int(dist[far]):
				far = n
	print("start ", Gm.pos, " mål ", far, " afstand ", dist[far])
	var path: Array = d.find_path(Gm.pos, far)
	_ok(path.size() == int(dist[far]) + 1, "vej fundet over kendte felter (%d skridt)" % (path.size() - 1))
	_ok(d.find_path(Gm.pos, Vector2i(L["w"] - 1, 0)).is_empty() or Gm.explored_for(1).has(Lv.key(Vector2i(L["w"] - 1, 0))), "ingen vej til ukendt felt")
	# The Seer's marker (coordinates as in the Seer's text).
	var sx: int = far.x + 1
	var sy: int = int(DBn.MAPS[0]["h"]) - far.y
	_ok(Gm.seer_cell(1, sx, sy) == far, "Seerens koordinater bliver til det rigtige felt")
	Gm.set_seer_mark(1, far)
	Gm.set_map_note(1, path[1], "Pas på")
	var am = d.automap
	var lines: Array = am.describe(far)
	_ok(" ".join(lines).contains("Seer"), "hover viser Seerens sted: " + str(lines))
	_ok(" ".join(am.describe(path[1])).contains("Pas på"), "hover viser noten")
	var stairs: Array = am.describe(L["up"][0])
	_ok(" ".join(stairs).contains("Stairs up") or " ".join(stairs).contains("Trappe op"), "hover viser trappe op: " + str(stairs))
	# Save and load the world: the marker and note stay.
	Gm.save_world()
	Gm.seer_mark = []
	Gm.map_notes = {}
	Gm.load_world()
	_ok(Gm.seer_mark_on(1) == far and Gm.map_note(1, path[1]) == "Pas på", "markør og note gemmes")
	# The big map + hover picture.
	d._open_big_map()
	await _wait(5)
	var bam = d.big_am
	var g: Dictionary = bam._grid
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(g["origin"]) + (Vector2(far) + Vector2(0.5, 0.5)) * float(g["cs"])
	bam._gui_input(ev)
	await _wait(3)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/mapmarks.png")
	# Walk here.
	d.steps_since_fight = -100000
	d._walk_start(path)
	for i in 3000:
		await process_frame
		if d.walk_path.is_empty():
			break
	if d.in_combat:
		print("(kampen afbrød turen ved ", Gm.pos, ")")
		_ok(d.walk_path.is_empty(), "turen stopper ved kamp")
	else:
		_ok(Gm.pos == far, "Gå hertil når frem (%s)" % str(Gm.pos))
		_ok(Gm.seer_mark_on(1).x < 0, "markøren forsvinder, når man kommer derhen")
	# Right-clicking the marker removes it.
	Gm.set_seer_mark(1, path[0])
	var rc := InputEventMouseButton.new()
	rc.button_index = MOUSE_BUTTON_RIGHT
	rc.pressed = true
	rc.position = Vector2(g["origin"]) + (Vector2(path[0]) + Vector2(0.5, 0.5)) * float(g["cs"])
	bam._gui_input(rc)
	_ok(Gm.seer_mark_on(1).x < 0, "højreklik fjerner markøren")
	# The menu on the big map.
	d._map_cell_menu(1, path[0], Vector2(100, 100))
	await _wait(2)
	var menu: PopupMenu = null
	for ch in d.get_children():
		if ch is PopupMenu:
			menu = ch
	_ok(menu != null and menu.item_count >= 2, "menu med Gå hertil og note")
	if menu != null:
		menu.hide()
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

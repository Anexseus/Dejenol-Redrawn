extends Control
## The dungeon itself: first-person 3D maze with grid movement, HUD, map and combat.

const Combat := preload("res://scripts/combat.gd")
const Automap := preload("res://scripts/automap.gd")
const MonsterSprites3D := preload("res://scripts/monster_sprites_3d.gd")
const DungeonTheme := preload("res://scripts/dungeon_theme.gd")

const CELL := 2.0
const WALL_H := 2.2
const EYE := 1.0
const MOVE_TIME := 0.16
## How far behind the square's middle the camera stands (the wall behind is at 1.0). As far back as it
## can be, so there is floor to see around the monsters. The same in and out of combat.
const CAM_BACK := 0.92

var arrive := false
var from_town := false
## Set on a level change (stairs, chute, teleport to another level and from town): the room
## you land in is read right away, so its monsters are there at once. The original's
## mdrmazShowMaze runs after every level change (MAINMOD2.BAS:3968-3969, 3988-3989;
## OpenDejenol DungeonWindow.ChangeLevel/SettleArea).
var enter_room := false
var start_msg := ""
## The messages survive a level change (the screen is rebuilt); a new trip from town starts fresh.
static var _log_hist: Array = []
const LOG_KEEP := 300
var keep_log := false

var level: Dictionary = {}
var grid: Array = []  # used by the map: grid[y][x] = 1 for rock

var sub: SubViewport
var world: Node3D
var camera: Camera3D
var rig: Node3D
var chest_nodes := {}
var boss_node: Node3D
var yaw := 0.0
var moving := false
var in_combat := false
var steps_since_fight := 0
var current_area := -1
var room_key := ""

var combat: PanelContainer
var chest_panel: VBoxContainer
var chest_who: OptionButton
var hot_btns: Array = []
## The monster figures in the 3D corridor (click one to select its group).
var m3d: Node3D
var sheets: Sheets
var automap: Control
var log_label: RichTextLabel
var party_box: VBoxContainer
var depth_label: Label
var facing_label: Label
var hint_label: Label


func setup(args: Dictionary) -> void:
	arrive = bool(args.get("arrive", false))
	from_town = bool(args.get("from_town", false))
	enter_room = bool(args.get("enter_room", false))
	start_msg = String(args.get("msg", ""))
	keep_log = bool(args.get("keep_log", false))
	if not keep_log:
		_log_hist.clear()


func _ready() -> void:
	level = Levels.get_level(Game.depth, DB.MAPS, Game.level_seed(Game.depth), DB.MAX_DEPTH)
	# The original's timAilment: every 4th second, also while standing still and during combat.
	var at := Timer.new()
	at.wait_time = 4.0
	at.autostart = true
	at.timeout.connect(_ailment_tick)
	add_child(at)
	grid = []
	for y in int(level["h"]):
		var row := []
		for x in int(level["w"]):
			row.append(0 if Levels.is_floor(level, Vector2i(x, y)) else 1)
		grid.append(row)
	if from_town or not Levels.is_floor(level, Game.pos):
		Game.pos = level["up"][0] if not level["up"].is_empty() else Levels.random_floor(level, Game.rng)
	if from_town and level["mordor"]:
		# As in the original: you stand on the stairs facing north.
		Game.facing = 0
	elif arrive or (not (keep_log and not enter_room) and not Levels.can_move(level, Game.pos, Game.facing)):
		# A change of look (keep_log without enter_room) keeps the direction, even toward a wall.
		for i in 4:
			if Levels.can_move(level, Game.pos, Game.facing):
				break
			Game.facing = (Game.facing + 1) % 4
	for c in Game.party:
		c["deepest"] = maxi(int(c.get("deepest", 0)), Game.depth)
	_build_hud()
	_build_world()
	# The monsters as figures in the corridor itself (own_art/monsters), when pictures exist.
	m3d = MonsterSprites3D.new()
	m3d.combat = combat
	m3d.open_fn = func(sq: Vector2i, dir: int) -> bool: return Levels.edge(level, sq, dir) == Levels.Edge.OPEN
	rig.add_child(m3d)
	yaw = -Game.facing * PI / 2.0
	rig.position = _cell_center(Game.pos)
	rig.rotation.y = yaw
	# If you stand in fog, water or quicksand when the screen opens, it is shown right away.
	var here := Levels.flags(level, Game.pos)
	_set_fog(here & Levels.FOG != 0)
	_set_floor_overlay(here)
	_was_anti = (here & (Levels.ANTI_MAGIC | Levels.EXTINGUISH)) != 0
	_reveal()
	_refresh_party()
	_update_labels()
	_show_chest()
	_update_hotkeys()
	# If the big map was open (for example before stairs), it is opened again.
	if Game.big_map_on:
		_open_big_map.call_deferred()
	# Level change: the earlier messages are shown again.
	if keep_log and not _log_hist.is_empty():
		for t in _log_hist:
			log_label.append_text(_log_look(String(t)) + "\n")
	if start_msg != "":
		msg(start_msg)
	if immersive and (not keep_log or _log_hist.size() <= 1):
		msg(Lang.t("[color=#a09070]Immersive: W/S = frem/tilbage, A/D = drej, Q/E = sidelæns, C = karakter, B = taske, X = besværgelser, M = kort, N = næste karakter, V = vinduer, Esc = indstillinger.[/color]"))
	elif pad_mode and (not keep_log or _log_hist.size() <= 1):
		msg(Lang.t("[color=#a09070]Controller: D-pad = gå og drej, LB/RB = sidelæns, A = handling, X = besværgelser, venstre pind = buffer-hjulet, L3 = karakter og taske.[/color]"))
	elif not keep_log or _log_hist.size() <= 1:
		msg(Lang.t("[color=#606060]Styring: W/S eller pile = frem/tilbage, A/D = drej, Q/E = sidelæns, ")
		+ Lang.t("Mellemrum = trapper, F = angrib, O = åbn kiste.[/color]"))
	Game.save_game()
	if not _carry_combat.is_empty():
		var cc := _carry_combat
		_carry_combat = {}
		room_key = String(cc["room_key"])
		in_combat = true
		chest_panel.visible = false
		_clear_hint()
		combat.get_parent().get_node("Idle").visible = false
		combat.call("resume", cc["snap"])
		if compact:
			_sync_compact()
		_refresh_party()
	elif enter_room and not level["areas"].is_empty():
		# The stairs square belongs to the room: if there are monsters, you meet them right away.
		# Without this they only came after you had been out of the room and walked in again.
		_check_room.call_deferred(Game.pos)


# --- Building the 3D world -------------------------------------------

func _build_world() -> void:
	world = Node3D.new()
	sub.add_child(world)

	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.35, 0.35)
	env.ambient_light_energy = 0.35
	env.fog_enabled = true
	env.fog_light_color = Color.BLACK
	env.fog_density = 0.07
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	var st_floor := SurfaceTool.new()
	var st_ceil := SurfaceTool.new()
	var st_wall := SurfaceTool.new()
	for st in [st_floor, st_ceil, st_wall]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Our own textures: several wall and floor variants, each in its own surface (variant 0 is st_wall/st_floor).
	var tset := DungeonTheme.load_set(Game.depth)
	var wsts: Array = [st_wall]
	var fsts: Array = [st_floor]
	if not tset.is_empty():
		for i in range(1, tset["walls"].size()):
			var t := SurfaceTool.new()
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
			wsts.append(t)
		for i in range(1, tset["floors"].size()):
			var t := SurfaceTool.new()
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
			fsts.append(t)
	var wn := wsts.size()

	# Doors: an arched opening in a stone wall, with a recessed wooden door (like the original's arching doors).
	var st_front := SurfaceTool.new()
	var st_leaf := SurfaceTool.new()
	var st_reveal := SurfaceTool.new()
	for st in [st_front, st_leaf, st_reveal]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var doors := 0
	var w := int(level["w"])
	var h := int(level["h"])
	# Stairs: a real staircase up toward a hole in the ceiling, or down into a hole in the floor.
	_stair_info = {}
	for sp in level["up"]:
		_stair_info["%d,%d" % [sp.x, sp.y]] = [false, _stair_dir(sp)]
	for sp in level["down"]:
		_stair_info["%d,%d" % [sp.x, sp.y]] = [true, _stair_dir(sp)]
	var st_stairs := SurfaceTool.new()
	st_stairs.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_treads = SurfaceTool.new()
	_st_treads.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_glow = SurfaceTool.new()
	_st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Modern look: ladders through a hatch instead of stairs (classic keeps the stairs).
	_ladders = Display.modern
	_st_ladder = SurfaceTool.new()
	_st_ladder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any_up := false
	for sk in _stair_info:
		if not bool(_stair_info[sk][0]):
			any_up = true
	# The stairs squares' floor, ceiling and walls get their own layer (2), so the stairs' light only hits them
	# and does not leak out to the squares next to them.
	var st_floor2 := SurfaceTool.new()
	var st_ceil2 := SurfaceTool.new()
	var st_wall2 := SurfaceTool.new()
	for st in [st_floor2, st_ceil2, st_wall2]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var walls2 := 0
	for y in h:
		for x in w:
			var p := Vector2i(x, y)
			if not Levels.is_floor(level, p):
				continue
			var x0 := x * CELL
			var x1 := (x + 1) * CELL
			var z0 := y * CELL
			var z1 := (y + 1) * CELL
			var sinfo = _stair_info.get("%d,%d" % [x, y])
			var lit := sinfo != null
			var stf: SurfaceTool = st_floor2 if lit else fsts[DungeonTheme.floor_pick(fsts.size(), Game.depth, p)]
			var stc: SurfaceTool = st_ceil2 if lit else st_ceil
			var stw_n: SurfaceTool = st_wall2 if lit else wsts[DungeonTheme.wall_pick(wn, Game.depth, p, 0)]
			var stw: SurfaceTool = st_wall2 if lit else wsts[DungeonTheme.wall_pick(wn, Game.depth, p, 3)]
			var stw_e: SurfaceTool = st_wall2 if lit or _stair_info.has("%d,%d" % [x + 1, y]) \
				else wsts[DungeonTheme.wall_pick(wn, Game.depth, p, 1)]
			var stw_s: SurfaceTool = st_wall2 if lit or _stair_info.has("%d,%d" % [x, y + 1]) \
				else wsts[DungeonTheme.wall_pick(wn, Game.depth, p, 2)]
			if sinfo != null and bool(sinfo[0]):
				if _ladders:
					_holed(stf, p, int(sinfo[1]), 0.0, Vector3.UP, LAD_S0, LAD_RW)
				else:
					_holed(stf, p, int(sinfo[1]), 0.0, Vector3.UP, STAIR_S0)
			else:
				_quad(stf, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1),
					Vector3(x0, 0, z1), Vector3.UP)
			if sinfo != null and not bool(sinfo[0]):
				if _ladders:
					_holed(stc, p, int(sinfo[1]), WALL_H, Vector3.DOWN, LAD_S0, LAD_RW)
				else:
					_holed(stc, p, int(sinfo[1]), WALL_H, Vector3.DOWN, STAIR_HOLE_UP)
			else:
				_quad(stc, Vector3(x0, WALL_H, z1), Vector3(x1, WALL_H, z1),
					Vector3(x1, WALL_H, z0), Vector3(x0, WALL_H, z0), Vector3.DOWN)
			if sinfo != null:
				_stair_geo(st_stairs, p, int(sinfo[1]), bool(sinfo[0]))
			# North and west: only outer walls toward rock/edge (inner walls are drawn from the neighbour).
			if not Levels.is_floor(level, p + Vector2i(0, -1)):
				walls2 += 1 if lit else 0
				var nw := _seal_end(p, p + Vector2i(0, -1), 3)
				var ne := _seal_end(p, p + Vector2i(0, -1), 1)
				_quad(stw_n, Vector3(x0 - nw, WALL_H + SEAL, z0), Vector3(x1 + ne, WALL_H + SEAL, z0),
					Vector3(x1 + ne, -SEAL, z0), Vector3(x0 - nw, -SEAL, z0), Vector3.BACK)
			if not Levels.is_floor(level, p + Vector2i(-1, 0)):
				walls2 += 1 if lit else 0
				var wn0 := _seal_end(p, p + Vector2i(-1, 0), 0)
				var ws0 := _seal_end(p, p + Vector2i(-1, 0), 2)
				_quad(stw, Vector3(x0, WALL_H + SEAL, z1 + ws0), Vector3(x0, WALL_H + SEAL, z0 - wn0),
					Vector3(x0, -SEAL, z0 - wn0), Vector3(x0, -SEAL, z1 + ws0), Vector3.RIGHT)
			# East and south: both outer walls and thin walls/doors between two cells.
			var e := Levels.edge(level, p, 1)
			# Found secret doors are shown as doors the next time the level is built.
			if e == Levels.Edge.SECRET and Game.knows_secret(Game.depth, p, 1):
				e = Levels.Edge.DOOR
			if e == Levels.Edge.WALL or e == Levels.Edge.SECRET:
				walls2 += 1 if stw_e == st_wall2 else 0
				var en0 := _seal_end(p, p + Vector2i(1, 0), 0)
				var es0 := _seal_end(p, p + Vector2i(1, 0), 2)
				_quad(stw_e, Vector3(x1, WALL_H + SEAL, z0 - en0), Vector3(x1, WALL_H + SEAL, z1 + es0),
					Vector3(x1, -SEAL, z1 + es0), Vector3(x1, -SEAL, z0 - en0), Vector3.LEFT)
			elif e == Levels.Edge.DOOR:
				doors += 1
				_door_geo(Vector3(x1, 0, (z0 + z1) / 2.0), Vector3(0, 0, 1), Vector3(1, 0, 0),
					st_front, st_leaf, st_reveal)
			var s := Levels.edge(level, p, 2)
			if s == Levels.Edge.SECRET and Game.knows_secret(Game.depth, p, 2):
				s = Levels.Edge.DOOR
			if s == Levels.Edge.WALL or s == Levels.Edge.SECRET:
				walls2 += 1 if stw_s == st_wall2 else 0
				var sw0 := _seal_end(p, p + Vector2i(0, 1), 3)
				var se0 := _seal_end(p, p + Vector2i(0, 1), 1)
				_quad(stw_s, Vector3(x1 + se0, WALL_H + SEAL, z1), Vector3(x0 - sw0, WALL_H + SEAL, z1),
					Vector3(x0 - sw0, -SEAL, z1), Vector3(x1 + se0, -SEAL, z1), Vector3.FORWARD)
			elif s == Levels.Edge.DOOR:
				doors += 1
				_door_geo(Vector3((x0 + x1) / 2.0, 0, z1), Vector3(-1, 0, 0), Vector3(0, 0, 1),
					st_front, st_leaf, st_reveal)

	var mesh := ArrayMesh.new()
	st_floor.commit(mesh)
	st_ceil.commit(mesh)
	st_wall.commit(mesh)
	# The original's wall, floor and ceiling if they are loaded, otherwise the game's own.
	var wall_t: Texture2D = MordorPics.ui_texture("wall")
	var floor_t: Texture2D = MordorPics.ui_texture("floor")
	var ceil_t: Texture2D = MordorPics.ui_texture("ceiling")
	if not tset.is_empty():
		wall_t = tset["walls"][0]
		if not tset["floors"].is_empty():
			floor_t = tset["floors"][0]
		if tset["ceil"] != null:
			ceil_t = tset["ceil"]
	mesh.surface_set_material(0, _mat(floor_t if floor_t != null else Tex.floor_tex(Game.depth)))
	mesh.surface_set_material(1, _mat(ceil_t if ceil_t != null else Tex.ceiling_tex(Game.depth)))
	mesh.surface_set_material(2, _mat(wall_t if wall_t != null else Tex.wall(Game.depth)))
	# Extra variants as surfaces 3+ (an empty SurfaceTool gives no surface).
	for i in range(1, wsts.size()):
		var wst: SurfaceTool = wsts[i]
		var before := mesh.get_surface_count()
		wst.commit(mesh)
		if mesh.get_surface_count() > before:
			mesh.surface_set_material(before, _mat(tset["walls"][i]))
	for i in range(1, fsts.size()):
		var fst: SurfaceTool = fsts[i]
		var before2 := mesh.get_surface_count()
		fst.commit(mesh)
		if mesh.get_surface_count() > before2:
			mesh.surface_set_material(before2, _mat(tset["floors"][i]))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	# The walls are thin surfaces: they must cast shadows from both sides, otherwise the stairs'
	# light leaks through in corners and edges to the rooms next door.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	world.add_child(mi)
	if not _stair_info.is_empty():
		var m2 := ArrayMesh.new()
		st_floor2.commit(m2)
		st_ceil2.commit(m2)
		m2.surface_set_material(0, mesh.surface_get_material(0))
		m2.surface_set_material(1, mesh.surface_get_material(1))
		if walls2 > 0:
			st_wall2.commit(m2)
			m2.surface_set_material(2, mesh.surface_get_material(2))
		var mi2 := MeshInstance3D.new()
		mi2.mesh = m2
		mi2.layers = 1 | 2
		world.add_child(mi2)
		var sm := st_stairs.commit()
		var n_tread := sm.get_surface_count()
		_st_treads.commit(sm)
		var has_tread := sm.get_surface_count() > n_tread
		var n_glow := sm.get_surface_count()
		if any_up:
			_st_glow.commit(sm)
		var n_lad := sm.get_surface_count()
		_st_ladder.commit(sm)
		if sm.get_surface_count() > n_lad:
			var lm := _mat(Tex.wood())
			lm.albedo_color = Color(0.55, 0.42, 0.3)
			sm.surface_set_material(n_lad, lm)
		_stairs_mi = MeshInstance3D.new()
		_stairs_mi.mesh = sm
		_stairs_mi.layers = 1 | 2
		# The steps' front edge and sides in stone, the steps themselves in the floor's material.
		# The front edges a little darker, so the individual steps can clearly be seen.
		var riser := _mat(wall_t if wall_t != null else Tex.wall(Game.depth))
		riser.albedo_color = Color(0.62, 0.62, 0.62)
		sm.surface_set_material(0, riser)
		if has_tread:
			sm.surface_set_material(n_tread, _mat(floor_t if floor_t != null else Tex.floor_tex(Game.depth)))
		if any_up and n_glow < n_lad:
			# The hole in the ceiling above the stairs up: a green light you cannot see through.
			var gm := StandardMaterial3D.new()
			gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gm.albedo_color = Color(0.55, 1.0, 0.6)
			sm.surface_set_material(n_glow, gm)
		world.add_child(_stairs_mi)
	if doors > 0:
		var dm := ArrayMesh.new()
		st_front.commit(dm)
		st_leaf.commit(dm)
		st_reveal.commit(dm)
		var wall_img: Image = null
		if not tset.is_empty():
			wall_img = (tset["walls"][0] as Texture2D).get_image()
			if wall_img != null and wall_img.is_compressed():
				wall_img.decompress()
		elif wall_t != null:
			wall_img = MordorPics.ui_image("wall")
		if wall_img == null:
			wall_img = Tex.wall(Game.depth).get_image()
		var frame_t: Texture2D = tset.get("frame") if not tset.is_empty() else null
		var door_t: Texture2D = tset.get("door") if not tset.is_empty() else null
		dm.surface_set_material(0, _cutout(frame_t if frame_t != null
			else Tex.door_frame(wall_img, DOOR_HW, DOOR_SPRING, CELL, WALL_H)))
		dm.surface_set_material(1, _cutout(door_t if door_t != null
			else Tex.door_leaf(DOOR_HW, DOOR_SPRING, LEAF_PAD)))
		dm.surface_set_material(2, _mat(Tex.reveal(wall_img)))
		var dmi := MeshInstance3D.new()
		dmi.mesh = dm
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		world.add_child(dmi)

	for p in level["up"]:
		_add_stairs(p, false)
	for p in level["down"]:
		_add_stairs(p, true)
	var prefix := "%d:" % Game.depth
	for k in Game.chests.keys():
		if String(k).begins_with(prefix):
			var xy := String(k).substr(prefix.length()).split(",")
			var cp := Vector2i(int(xy[0]), int(xy[1]))
			if not Game.chest_at(Game.depth, cp).is_empty():
				_add_chest(cp)
	if level["boss"].x >= 0 and not Game.boss_dead and Display.boss:
		_add_boss_marker(level["boss"])

	# The camera stands at the back of the square (like the original's picture), so the wall or door
	# straight ahead is seen whole with a bit of the side walls. `rig` is the square's middle and turns.
	rig = Node3D.new()
	world.add_child(rig)
	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 78
	if UI.skinned and Display.monsters3d:
		# The wide picture (3:2): the same vertical view as the square one, more at the sides.
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = 70     # middle ground: the monsters fill well, but the head clears the list
	camera.near = 0.05
	camera.position = Vector3(0, 0, CAM_BACK)
	rig.add_child(camera)
	camera.current = true
	var torch := OmniLight3D.new()
	torch_light = torch
	torch.light_color = Color(1.0, 0.8, 0.55)
	torch.light_energy = 1.8
	torch.omni_range = 11.0
	torch.omni_attenuation = 1.3
	torch.position = Vector3(0, 0.1, 0.2)
	camera.add_child(torch)


var torch_light: OmniLight3D
var _flick := 0.0


## The torch flickers a little.
var compact := false
var right_col: Control
var chest_btns: HFlowContainer
var idle_warn: Label
var join_note: Label
var _warn_t := 0.0


## Hostile monsters attack, but nobody in the party is set to Fight: show a blinking message.
func _update_idle_warn(delta: float) -> void:
	if idle_warn == null or combat == null:
		return
	var show := false
	if combat.visible and bool(combat.get("hostile")) and not bool(combat.get("paused")):
		show = true
		for i in Game.party.size():
			if Game.party[i]["alive"] and String(combat.call("mode_of", i)) == "fight":
				show = false
				break
	var unarmed := Game.party_unarmed(combat.get("orders"))
	if combat.visible and bool(combat.get("hostile")) and not bool(combat.get("paused")) and unarmed:
		show = true   # Fight does nothing without a weapon
	if show:
		var txt0 := NO_WEAPON if unarmed else ("You are not attacking!\nPress A to fight." if pad_mode
			else "You are not attacking!\nPress F to fight.")
		if idle_warn.text != txt0:
			idle_warn.text = txt0
	if show != idle_warn.visible:
		idle_warn.visible = show
		_warn_t = 0.0
	if show:
		_warn_t += delta
		idle_warn.modulate.a = 0.65 + 0.35 * cos(_warn_t * 4.0)
	# Monsters offer to join the party: green message with a black outline in the 3D picture.
	if join_note == null:
		return
	var offer: Array = combat.get("join_offer")
	var jshow := combat.visible and not offer.is_empty() and not idle_warn.visible
	if jshow:
		var txt := Lang.t("%s tilbyder at slutte sig til jer!\nTryk R3 for at tage imod." if pad_mode
			else "%s tilbyder at slutte sig til jer!\nTryk J for at tage imod.") % String(combat.get("join_name"))
		if join_note.text != txt:
			join_note.text = txt
	join_note.visible = jshow


const NO_WEAPON := "You have no weapon!\nEquip one, or buy one in the General Store."


## Shows the 3D picture once the SubViewport has drawn a few frames at its final size.
func _reveal_view(svc: SubViewportContainer) -> void:
	var last := Vector2i(-1, -1)
	var stable := 0
	for i in 30:
		await RenderingServer.frame_post_draw
		if not is_instance_valid(svc) or sub == null:
			return
		if sub.size == last and sub.size.x > 1:
			stable += 1
			if stable >= 2:
				break
		else:
			stable = 0
			last = sub.size
	if is_instance_valid(svc):
		svc.modulate.a = 1.0


## Light text with a dark outline, so it can be read on top of the 3D picture.
static func _ol(l: Label, col: Color = UI.SKIN_TITLE) -> Label:
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	return l


## The combat parts above/below the 3D window follow the combat; the side panel only for the chest.
func _sync_compact() -> void:
	if not compact or combat == null:
		return
	var on: bool = combat.visible
	var h: Control = combat.get("header")
	if h.visible != on:
		h.visible = on
		(combat.get("footer") as Control).visible = on
	var sl: Label = combat.get("status_lbl")
	sl.visible = sl.text != ""
	if right_col.visible:
		right_col.visible = false
	if chest_btns.visible != chest_panel.visible:
		chest_btns.visible = chest_panel.visible


func _process(delta: float) -> void:
	_walk_tick()
	_sync_compact()
	_update_idle_warn(delta)
	_pad_move(delta)
	_pad_guide_tick(delta)
	_hide_stairs_if_inside()
	if torch_light == null:
		return
	_flick += delta
	torch_light.light_energy = 1.8 + sin(_flick * 9.0) * 0.06 + sin(_flick * 23.0) * 0.04 + randf_range(-0.03, 0.03)


## If the camera stands inside a staircase up (when you turn your back to it), the steps are hidden,
## so you do not see them from the inside.
func _hide_stairs_if_inside() -> void:
	if _stairs_mi == null or camera == null or not camera.is_inside_tree():
		return
	# The square the camera stands in right now (also in the middle of a step), not the square you are heading to.
	var cp := camera.global_position
	var cell := Vector2i(floori(cp.x / CELL), floori(cp.z / CELL))
	var key := "%d,%d" % [cell.x, cell.y]
	var info = _stair_info.get(key)
	if info == null or bool(info[0]) or _ladders:
		_stairs_mi.visible = true
		return
	var d := int(info[1])
	var dv := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var f := Vector3(dv[d].x, 0, dv[d].y)
	var rr := Vector3(-f.z, 0, f.x)
	var rel := cp - Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)
	var s := rel.dot(f) / (CELL * 0.5)
	var r := rel.dot(rr) / (CELL * 0.5)
	var h := (s - STAIR_S0) / (1.0 - STAIR_S0) * (WALL_H + 0.6)
	_stairs_mi.visible = not (s > STAIR_S0 - 0.15 and absf(r) < STAIR_RW + 0.1 and camera.global_position.y < h + 0.25)


## The doorway: half width, the height where the arch starts, and how deep the door sits.
## The walls go slightly beyond the floor and ceiling, so light with shadows does not leak through the joints.
const SEAL := 0.06
const DOOR_HW := 0.56
const DOOR_SPRING := 1.18
## Only a little out from the wall: before, the door stuck out 14 cm (later 3.5 cm), which gave a visible edge where the door wall meets the neighbouring wall.
const DOOR_DEPTH := 0.012
const LEAF_PAD := 0.05


## One door on the edge: stone wall with an arched hole on both sides (DOOR_DEPTH out), the wooden door in the middle,
## and the reveal (the inner stone sides) in between.
func _door_geo(c: Vector3, along: Vector3, nrm: Vector3, st_front: SurfaceTool, st_leaf: SurfaceTool,
		st_reveal: SurfaceTool) -> void:
	var half := CELL / 2.0
	var up := Vector3.UP
	var quv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for side in [-1.0, 1.0]:
		var o: Vector3 = c + nrm * DOOR_DEPTH * side
		_oquad(st_front, [o - along * half + up * WALL_H, o + along * half + up * WALL_H,
			o + along * half, o - along * half], quv, nrm * side)
	# The wooden door covers the opening with a little overlap; the rest is cut away in the texture. One side each way,
	# so it is lit like the walls.
	var lw := DOOR_HW + LEAF_PAD
	var lh := DOOR_SPRING + DOOR_HW + LEAF_PAD
	for side2 in [-1.0, 1.0]:
		var o2: Vector3 = c + nrm * 0.004 * side2
		_oquad(st_leaf, [o2 - along * lw + up * lh, o2 + along * lw + up * lh, o2 + along * lw, o2 - along * lw],
			quv, nrm * side2)
	# The reveal: the opening's outline, from the left foot up over the arch and down to the right foot.
	var pts := [Vector2(-DOOR_HW, 0), Vector2(-DOOR_HW, DOOR_SPRING)]
	var segs := 14
	for i in range(1, segs):
		var a := PI - PI * i / segs
		pts.append(Vector2(cos(a) * DOOR_HW, DOOR_SPRING + sin(a) * DOOR_HW))
	pts.append(Vector2(DOOR_HW, DOOR_SPRING))
	pts.append(Vector2(DOOR_HW, 0))
	var run := 0.0
	for i in pts.size() - 1:
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[i + 1]
		var a0 := c + along * p0.x + up * p0.y
		var a1 := c + along * p1.x + up * p1.y
		var seg := p0.distance_to(p1)
		var mid := (p0 + p1) / 2.0
		var inward := Vector3.ZERO - (along * mid.x + up * (mid.y - DOOR_SPRING if mid.y > DOOR_SPRING else 0.0))
		var u0 := run / 1.0
		var u1 := (run + seg) / 1.0
		run += seg
		var verts := [a0 + nrm * DOOR_DEPTH, a1 + nrm * DOOR_DEPTH, a1 - nrm * DOOR_DEPTH, a0 - nrm * DOOR_DEPTH]
		var uvs := [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 0.25), Vector2(u0, 0.25)]
		_oquad(st_reveal, verts, uvs, inward.normalized() if inward.length() > 0.001 else nrm)


## A quad with the right front side: Godot flips the normal on back faces, so the winding must
## match the normal, otherwise the surface turns dark (the front is clockwise: cross · normal < 0).
func _oquad(st: SurfaceTool, pts: Array, uvs: Array, nrm: Vector3) -> void:
	var p0: Vector3 = pts[0]
	var p1: Vector3 = pts[1]
	var p2: Vector3 = pts[2]
	var order := [0, 1, 2, 0, 2, 3]
	if (p1 - p0).cross(p2 - p0).dot(nrm) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i in order:
		st.set_normal(nrm)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


func _cutout(tex: Texture2D) -> StandardMaterial3D:
	var m := _mat(tex)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	return m



## A wall between cells a and b only goes SEAL beyond the corner on the side dir if both cells
## on that side (a+dir and b+dir) are rock. Otherwise the piece would show: at an outer corner
## it sticks out as a vertical edge (walls are thin and seen from both sides), and along a
## straight wall it overlaps the neighbouring wall and flickers.
func _seal_end(a: Vector2i, b: Vector2i, dir: int) -> float:
	var d: Vector2i = Game.DIRS[dir]
	if Levels.is_floor(level, a + d) or Levels.is_floor(level, b + d):
		return 0.0
	return SEAL

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3) -> void:
	var pts := [a, b, c, d]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(nrm)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])


func _mat(tex: Texture2D, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if Display.hd else BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _add_stairs(p: Vector2i, down: bool) -> void:
	# The stairs themselves are built with the walls (_stair_geo); here only the coloured light: green up, red down.
	var info = _stair_info.get("%d,%d" % [p.x, p.y], [down, 0])
	var glow := OmniLight3D.new()
	glow.light_color = Color(1, 0.35, 0.25) if down else Color(0.4, 1, 0.5)
	glow.light_energy = 1.0 if down else 1.8
	glow.omni_range = 2.8 if down else 3.4
	# The light only hits layer 2 (the stairs square itself), so it does not leak out through the walls.
	glow.light_cull_mask = 2
	glow.shadow_enabled = true
	# Up: the light sits right below the hole in the ceiling, so it falls down over the steps and the square.
	glow.position = _sl(p, int(info[1]), 0.45, 0.0, -0.9) if down else _sl(p, int(info[1]), 0.1, 0.0, WALL_H - 0.35)
	world.add_child(glow)


# --- Stairs ---------------------------------------------------------------------

## Where the stairs start (s from -1 at the open side to +1 at the wall), and how wide they are.
const STAIR_S0 := -0.2
const STAIR_HOLE_UP := 0.25
const STAIR_RW := 0.72
const STAIR_STEPS := 8
const STAIR_DEEP := 2.7
var _stair_info := {}
var _stairs_mi: MeshInstance3D
var _st_treads: SurfaceTool
var _st_glow: SurfaceTool
var _st_ladder: SurfaceTool
var _ladders := false
## The ladder's hatch: from s = LAD_S0 in to the wall, |r| < LAD_RW.
const LAD_S0 := 0.3
const LAD_RW := 0.42


## The stairs run toward a wall (so you can walk onto the square from the open sides).
func _stair_dir(p: Vector2i) -> int:
	# Preferably toward a wall with an open side right opposite, so you see the stairs from the front when you arrive.
	for d in [0, 1, 2, 3]:
		if Levels.edge(level, p, d) == Levels.Edge.WALL and Levels.edge(level, p, (d + 2) % 4) == Levels.Edge.OPEN:
			return d
	for d in [0, 1, 2, 3]:
		if Levels.edge(level, p, d) == Levels.Edge.WALL:
			return d
	for d in [0, 1, 2, 3]:
		if Levels.edge(level, p, d) != Levels.Edge.OPEN:
			return d
	return 0


## Point in square p: s along the stairs (toward the wall), r across, y in height (s and r from -1 to 1).
func _sl(p: Vector2i, d: int, s: float, r: float, y: float) -> Vector3:
	var dv := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var f := Vector3(dv[d].x, 0, dv[d].y)
	var rr := Vector3(-f.z, 0, f.x)
	var c := Vector3((p.x + 0.5) * CELL, 0, (p.y + 0.5) * CELL)
	return c + f * (s * CELL * 0.5) + rr * (r * CELL * 0.5) + Vector3(0, y, 0)


## A horizontal surface in the square (s0..s1, r0..r1) at height y.
func _flat(st: SurfaceTool, p: Vector2i, d: int, s0: float, s1: float, r0: float, r1: float, y: float, nrm: Vector3) -> void:
	var pts := [_sl(p, d, s0, r0, y), _sl(p, d, s1, r0, y), _sl(p, d, s1, r1, y), _sl(p, d, s0, r1, y)]
	var uvs := []
	for q in pts:
		uvs.append(Vector2((q as Vector3).x, (q as Vector3).z) / CELL)
	_oquad(st, pts, uvs, nrm)


## Floor or ceiling with a hole for the stairs (s from `from` to the wall, |r| < STAIR_RW).
func _holed(st: SurfaceTool, p: Vector2i, d: int, y: float, nrm: Vector3, from: float, rw: float = STAIR_RW) -> void:
	_flat(st, p, d, -1.0, from, -1.0, 1.0, y, nrm)
	_flat(st, p, d, from, 1.0, -1.0, -rw, y, nrm)
	_flat(st, p, d, from, 1.0, rw, 1.0, y, nrm)


## A box in the square's own axes: s0..s1, r0..r1, y0..y1. `faces` can leave out sides (bitmask:
## 1 -s, 2 +s, 4 -r, 8 +r, 16 bottom, 32 top); `inward` turns the faces inward (for a shaft).
func _box(st: SurfaceTool, p: Vector2i, d: int, s0: float, s1: float, r0: float, r1: float,
		y0: float, y1: float, faces: int = 63, inward: bool = false) -> void:
	var dv := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var f := Vector3(dv[d].x, 0, dv[d].y)
	var rr := Vector3(-f.z, 0, f.x)
	var k := -1.0 if inward else 1.0
	var sides := [
		[1, [_sl(p, d, s0, r0, y0), _sl(p, d, s0, r1, y0), _sl(p, d, s0, r1, y1), _sl(p, d, s0, r0, y1)], -f],
		[2, [_sl(p, d, s1, r0, y0), _sl(p, d, s1, r1, y0), _sl(p, d, s1, r1, y1), _sl(p, d, s1, r0, y1)], f],
		[4, [_sl(p, d, s0, r0, y0), _sl(p, d, s1, r0, y0), _sl(p, d, s1, r0, y1), _sl(p, d, s0, r0, y1)], -rr],
		[8, [_sl(p, d, s0, r1, y0), _sl(p, d, s1, r1, y0), _sl(p, d, s1, r1, y1), _sl(p, d, s0, r1, y1)], rr],
		[16, [_sl(p, d, s0, r0, y0), _sl(p, d, s1, r0, y0), _sl(p, d, s1, r1, y0), _sl(p, d, s0, r1, y0)], Vector3.DOWN],
		[32, [_sl(p, d, s0, r0, y1), _sl(p, d, s1, r0, y1), _sl(p, d, s1, r1, y1), _sl(p, d, s0, r1, y1)], Vector3.UP],
	]
	for sd in sides:
		if not (faces & int(sd[0])):
			continue
		var pts: Array = sd[1]
		var n: Vector3 = sd[2] * k
		# The stones follow the world, so the steps get the same pattern as the walls.
		var uvs := []
		for q in pts:
			var v: Vector3 = q
			if absf(n.y) > 0.5:
				uvs.append(Vector2(v.x, v.z) / CELL)
			elif absf(n.x) > 0.5:
				uvs.append(Vector2(v.z, -v.y) / CELL)
			else:
				uvs.append(Vector2(v.x, -v.y) / CELL)
		_oquad(st, pts, uvs, n)


## The stairs themselves: steps up toward a hole in the ceiling with a dark shaft above, or steps down into a
## well in the floor.
func _stair_geo(st: SurfaceTool, p: Vector2i, d: int, down: bool) -> void:
	if _ladders:
		_ladder_geo(st, p, d, down)
		return
	var n := STAIR_STEPS
	var run := (1.0 - STAIR_S0) / n
	if down:
		var rise := STAIR_DEEP / (n + 1)
		for i in n:
			var s0 := STAIR_S0 + run * i
			var top := -rise * (i + 1)
			_box(st, p, d, s0 + 0.001, s0 + run, -STAIR_RW, STAIR_RW, -STAIR_DEEP - 0.1, top, 1)
			_flat(_st_treads, p, d, s0, s0 + run, -STAIR_RW, STAIR_RW, top, Vector3.UP)
		# The well's sides, end and front edge (facing inward).
		_box(st, p, d, STAIR_S0, 1.0, -STAIR_RW, STAIR_RW, -STAIR_DEEP - 0.1, 0.0, 1 | 2 | 4 | 8, true)
	else:
		var rise2 := (WALL_H + 0.6) / n
		for i in n:
			var s0b := STAIR_S0 + run * i
			_box(st, p, d, s0b, s0b + run, -STAIR_RW, STAIR_RW, 0.0, rise2 * (i + 1), 1 | 4 | 8)
			_flat(_st_treads, p, d, s0b, s0b + run, -STAIR_RW, STAIR_RW, rise2 * (i + 1), Vector3.UP)
		# A short shaft above the hole in the ceiling, and at the top a green light instead of a lid.
		_box(st, p, d, STAIR_HOLE_UP, 1.0, -STAIR_RW, STAIR_RW, WALL_H, WALL_H + 0.7, 1 | 2 | 4 | 8, true)
		_flat(_st_glow, p, d, STAIR_HOLE_UP, 1.0, -STAIR_RW, STAIR_RW, WALL_H + 0.7, Vector3.DOWN)


## Modern look: a hatch in the floor (down) or the ceiling (up) with a wooden ladder up the wall.
func _ladder_geo(st: SurfaceTool, p: Vector2i, d: int, down: bool) -> void:
	var y0 := -STAIR_DEEP if down else 0.0
	var y1 := 0.95 if down else WALL_H + 0.7
	if down:
		# The shaft's sides in stone and a dark bottom.
		_box(st, p, d, LAD_S0, 1.0, -LAD_RW, LAD_RW, -STAIR_DEEP - 0.1, 0.0, 1 | 2 | 4 | 8, true)
		_flat(_st_treads, p, d, LAD_S0, 1.0, -LAD_RW, LAD_RW, -STAIR_DEEP, Vector3.UP)
	else:
		_box(st, p, d, LAD_S0, 1.0, -LAD_RW, LAD_RW, WALL_H, WALL_H + 0.7, 1 | 2 | 4 | 8, true)
		_flat(_st_glow, p, d, LAD_S0, 1.0, -LAD_RW, LAD_RW, WALL_H + 0.7, Vector3.DOWN)
	# The hatch's wooden frame around the hole.
	var fy := 0.0 if down else WALL_H
	var fh := 0.04 if down else -0.04
	var fw := 0.07
	var ya := minf(fy, fy + fh)
	var yb := maxf(fy, fy + fh)
	_box(_st_ladder, p, d, LAD_S0 - fw, LAD_S0, -LAD_RW - fw, LAD_RW + fw, ya, yb)
	_box(_st_ladder, p, d, LAD_S0, 1.0, -LAD_RW - fw, -LAD_RW, ya, yb)
	_box(_st_ladder, p, d, LAD_S0, 1.0, LAD_RW, LAD_RW + fw, ya, yb)
	# The ladder: two rails and rungs up the wall.
	var s0 := 0.84
	var s1 := 0.92
	for rs in [-0.27, 0.27]:
		_box(_st_ladder, p, d, s0, s1, rs - 0.035, rs + 0.035, y0, y1)
	var y := y0 + 0.2
	while y < y1 - 0.05:
		_box(_st_ladder, p, d, s0 + 0.015, s1 - 0.015, -0.235, 0.235, y, y + 0.04)
		y += 0.3


func _add_chest(p: Vector2i) -> void:
	var node := Node3D.new()
	node.position = Vector3((p.x + 0.5) * CELL, 0, (p.y + 0.5) * CELL)
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.45, 0.5)
	var body := MeshInstance3D.new()
	body.mesh = box
	body.material_override = _mat(Tex.wood())
	body.position.y = 0.225
	node.add_child(body)
	var lid := MeshInstance3D.new()
	var lid_mesh := BoxMesh.new()
	lid_mesh.size = Vector3(0.84, 0.12, 0.54)
	lid.mesh = lid_mesh
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.85, 0.65, 0.2)
	gm.metallic = 0.6
	gm.roughness = 0.4
	lid.material_override = gm
	lid.position.y = 0.5
	node.add_child(lid)
	# By default the chest is only seen in the chest window; the 3D box can be turned on under Options.
	node.visible = Display.chests3d
	world.add_child(node)
	chest_nodes["%d,%d" % [p.x, p.y]] = node


func _add_boss_marker(p: Vector2i) -> void:
	boss_node = Node3D.new()
	boss_node.position = Vector3((p.x + 0.5) * CELL, 0, (p.y + 0.5) * CELL)
	var light := OmniLight3D.new()
	light.light_color = Color(0.8, 0.1, 0.9)
	light.light_energy = 2.0
	light.omni_range = 5.0
	light.shadow_enabled = true
	light.position.y = 1.0
	boss_node.add_child(light)
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	orb.mesh = sphere
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.2, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.7, 0.1, 0.9)
	m.emission_energy_multiplier = 2.0
	orb.material_override = m
	orb.position.y = 1.1
	boss_node.add_child(orb)
	world.add_child(boss_node)


# --- HUD -------------------------------------------------------------------

func _build_hud() -> void:
	pad_mode = UI.pad_ui
	immersive = not pad_mode and Display.modern and Display.immersive
	full_view = pad_mode or immersive
	if full_view:
		_build_pad_hud()
		return
	add_child(UI.desktop())
	# Classic: toolbar at the top as in the original (and in town), the windows below it.
	desk = self
	if not UI.skinned:
		_build_toolbar()
		desk = Control.new()
		desk.set_anchors_preset(Control.PRESET_FULL_RECT)
		desk.offset_top = 38
		desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(desk)

	# --- The Dungeon window: 3D view, arrows, message line and buttons ---
	# The character window and Objects & Spells, the same as in town.
	sheets = Sheets.new()
	sheets.say_fn = msg
	sheets.give_check = func() -> String:
		return "You cannot trade items during combat!" if in_combat else ""
	sheets.changed_fn = _sheet_changed
	sheets.use_fn = _use_entry
	sheets.let_go_fn = _companion_let_go
	add_child(sheets)
	sheets.build()
	UI.place(sheets.char_win, 0.0, 0.0, 0.25, 0.62)
	WinLayout.manage(sheets.char_win, "dungeon", "char")
	desk.add_child(sheets.char_win)
	UI.place(sheets.obj_win, 0.75, 0.42, 1.0, 0.70 if Display.touch_pad else 1.0)
	WinLayout.manage(sheets.obj_win, "dungeon", "objects")
	desk.add_child(sheets.obj_win)
	if Display.touch_pad:
		_build_touch_pad()

	var dw := UI.window("Dungeon")
	view_win = dw
	UI.place(dw, 0.25, 0.0, 0.75, 0.62)
	WinLayout.manage(dw, "dungeon", "view")
	desk.add_child(dw)
	var dbody := UI.vbox(4)
	UI.window_body(dw).add_child(dbody)
	var top := UI.hbox(6)
	dbody.add_child(UI.expand(top))

	var left := UI.vbox(4)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fantasy UI with monsters in 3D: the 3D window gets more room (the monster picture in the combat panel is not shown).
	# Classic: a small picture on the left and a big monster box on the right, as in the original.
	left.size_flags_stretch_ratio = 1.6 if UI.skinned and Display.monsters3d else (1.0 if UI.skinned else 0.42)
	top.add_child(left)
	facing_label = UI.label("", 16)
	facing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fl_bg := PanelContainer.new()
	fl_bg.add_child(facing_label)
	left.add_child(fl_bg)
	# Fantasy UI with monsters in 3D: the combat list on top of and buttons below the 3D window,
	# and no side panel (it is only shown when there is a chest).
	compact = UI.skinned and Display.monsters3d
	var holder := AspectRatioContainer.new()
	# Without a side panel there is room in width: a wider picture (the camera keeps the height).
	holder.ratio = 1.5 if compact else 1.0
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if UI.skinned:
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		# Classic: the picture is square with the arrows right below, as in the original.
		holder.resized.connect(func():
			if absf(holder.custom_minimum_size.y - holder.size.x) > 1.0:
				holder.custom_minimum_size.y = holder.size.x)
	left.add_child(holder)
	var view_frame := Control.new()
	holder.add_child(view_frame)
	# Black base under the 3D picture, so nothing but black is ever seen while it is built.
	_build_view(view_frame)
	var arrows := UI.hbox(2)
	var arrow_row := UI.hbox(12)
	arrow_row.alignment = BoxContainer.ALIGNMENT_CENTER if UI.skinned else BoxContainer.ALIGNMENT_BEGIN
	left.add_child(arrow_row)
	arrow_row.add_child(arrows)
	arrows.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrows.alignment = BoxContainer.ALIGNMENT_CENTER
	if UI.skinned:
		arrows.add_child(_arrow_button(3, _turn.bind(-1), Lang.t("Drej V")))
		arrows.add_child(_arrow_button(0, _step.bind(0), Lang.t("Frem")))
		arrows.add_child(_arrow_button(2, _step.bind(2), Lang.t("Tilbage")))
		arrows.add_child(_arrow_button(1, _turn.bind(1), Lang.t("Drej H")))
	else:
		# The original: left, forward, right, a gap, back.
		arrows.add_child(_arrow_button(3, _turn.bind(-1), Lang.t("Drej V")))
		arrows.add_child(_arrow_button(0, _step.bind(0), Lang.t("Frem")))
		arrows.add_child(_arrow_button(1, _turn.bind(1), Lang.t("Drej H")))
		var gap := Control.new()
		gap.custom_minimum_size.x = 16
		arrows.add_child(gap)
		arrows.add_child(_arrow_button(2, _step.bind(2), Lang.t("Tilbage")))
	# Fantasy UI: no mouse arrows (keyboard/click on the map is used instead).
	arrow_row.visible = not compact
	var cslot_bot := UI.vbox(0)
	cslot_bot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Fixed room for the button row, so the 3D picture does not change size when the buttons
	# come and go (combat, chest). Only the row's own wrapping can make it taller.
	if compact:
		cslot_bot.custom_minimum_size.y = 34
	# The combat buttons are on their own row below the arrows.
	left.add_child(cslot_bot)
	if not UI.skinned:
		var fill := Control.new()
		fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.add_child(fill)

	# The right part of the window: the monsters (the combat)
	var right := UI.vbox(4)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.3
	top.add_child(right)
	var mon_frame := PanelContainer.new()
	var mf := StyleBoxFlat.new()
	mf.bg_color = Color(0.68, 0.68, 0.68)
	mf.border_color = UI.SHADOW
	mf.set_border_width_all(2)
	mon_frame.add_theme_stylebox_override("panel", UI.skinned_or("field", mf))
	right.add_child(UI.expand(mon_frame))
	var idle := UI.wrap_label(Lang.t("Ingen monstre i nærheden."), 15, UI.DIM)
	idle.name = "Idle"
	idle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	idle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mon_frame.add_child(idle)
	chest_panel = UI.vbox(6)
	chest_panel.visible = false
	mon_frame.add_child(chest_panel)
	combat = Combat.new()
	combat.set("log_fn", msg_quiet)
	combat.set("refresh_fn", _refresh_party)
	combat.set("open_fn", _open_from_combat)
	combat.set("teleport_fn", _ask_teleport)
	combat.connect("finished", _on_combat_finished)
	mon_frame.add_child(combat)
	right_col = right
	if compact:
		combat.call("make_compact")
		# The monster list and status are on top of the 3D picture (at the top), the buttons by the arrows.
		var hd: VBoxContainer = combat.get("header")
		hd.reparent(view_frame)
		hd.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 6)
		hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pr: Label = combat.get("prompt")
		pr.reparent(hd)
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pr.add_theme_color_override("font_color", UI.SKIN_TITLE)
		pr.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		pr.add_theme_constant_override("outline_size", 5)
		var tb: PanelContainer = combat.get("trap_box")
		tb.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		var tl: Label = combat.get("trap_lbl")
		tl.add_theme_color_override("font_color", UI.SKIN_TITLE)
		tl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		tl.add_theme_constant_override("outline_size", 5)
		var sl: Label = combat.get("status_lbl")
		sl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		sl.add_theme_constant_override("outline_size", 5)
		sl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
		(combat.get("footer") as Control).reparent(cslot_bot)
		# The chest the same way: information on top of the 3D picture, the buttons below it.
		chest_panel.reparent(view_frame)
		chest_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 6)
		chest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chest_btns = HFlowContainer.new()
		chest_btns.alignment = FlowContainer.ALIGNMENT_CENTER
		chest_btns.add_theme_constant_override("h_separation", 5)
		chest_btns.visible = false
		cslot_bot.add_child(chest_btns)
		(combat.get("buttons") as HFlowContainer).alignment = FlowContainer.ALIGNMENT_CENTER
		_sync_compact()

	hint_label = UI.label("", 16)
	hint_label.clip_text = true
	dbody.add_child(hint_label)
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 3)
	bar.add_theme_constant_override("v_separation", 3)
	dbody.add_child(bar)
	# The original's button row: shortcuts 1-10, Map, Fight, Spell, Open, Exit.
	for i in 10:
		var hb := UI.button(str((i + 1) % 10 if i < 9 else 10), _hotkey.bind(i))
		hb.custom_minimum_size.x = 22
		hb.add_theme_font_size_override("font_size", 12)
		hot_btns.append(hb)
		bar.add_child(hb)
	if not UI.skinned:
		# The original's row: 1-10, Map, Pickup, Drop, Fight, Spell, Take, Open, Exit.
		# Take takes stairs and chutes; Join, Game Options and Manual are in the toolbar.
		var sp := Control.new()
		sp.custom_minimum_size.x = 4
		bar.add_child(sp)
		bar.add_child(UI.button("Map", _toggle_big_map))
		bar.add_child(UI.button("Pickup", _pickup))
		bar.add_child(UI.button("Drop", func(): sheets.call("_item_drop")))
		bar.add_child(UI.button("Fight", _fight_button))
		bar.add_child(UI.button("Spell", _spell_button))
		stairs_btn = UI.button("Take", _interact)
		bar.add_child(stairs_btn)
		bar.add_child(UI.button("Open", _open_key))
		bar.add_child(UI.button("Exit", _ask_exit))
		# The whole row on one line as in the original.
		for b in bar.get_children():
			if b is Button:
				b.add_theme_font_size_override("font_size", 13)
				b.custom_minimum_size.x = 0
				# Narrower edges, so all the buttons fit on one line.
				for st in ["normal", "hover", "pressed", "disabled", "focus"]:
					var sb: StyleBox = b.get_theme_stylebox(st)
					if sb != null:
						var sb2 := sb.duplicate() as StyleBox
						sb2.content_margin_left = 5
						sb2.content_margin_right = 5
						b.add_theme_stylebox_override(st, sb2)
		bar.add_theme_constant_override("h_separation", 2)
	else:
		bar.add_child(UI.button("Map", _toggle_big_map))
		bar.add_child(UI.button("Pickup", _pickup))
		bar.add_child(UI.button("Fight", _fight_button))
		bar.add_child(UI.button("Spell", _spell_button))
		bar.add_child(UI.button("Open", _open_key))
		# The stairs with the mouse or a finger (otherwise Space or A on the controller).
		stairs_btn = UI.button("Stairs", _interact)
		bar.add_child(stairs_btn)
		bar.add_child(UI.button("Join", _ask_join))
		bar.add_child(UI.button("Exit", _ask_exit))
		bar.add_child(UI.button("Game Options", func(): _open_options()))
		bar.add_child(UI.button("Manual", func(): ManualDialog.open(self)))
		depth_label = UI.label("", 13, UI.DIM)
		bar.add_child(depth_label)

	# --- Automap ---
	map_win = UI.window("Automap (Level %d)" % Game.depth)
	UI.place(map_win, 0.75, 0.0, 1.0, 0.42)
	WinLayout.manage(map_win, "dungeon", "automap")
	desk.add_child(map_win)
	automap = Automap.new()
	automap.set("dungeon", self)
	automap.set("on_double", _open_big_map)
	UI.window_body(map_win).add_child(UI.expand(automap))
	# Arrows in the title bar to see the other levels the party has been on (like the big map).
	var title_bar: Control = map_win.get_child(0).get_child(0)
	var mbar := UI.hbox(0)
	mbar.size_flags_horizontal = Control.SIZE_SHRINK_END
	mbar.add_theme_constant_override("separation", 0)
	title_bar.add_child(mbar)
	mbar.add_child(_mini_btn("▲", func(): _mini_level(-1)))
	mbar.add_child(_mini_btn("▼", func(): _mini_level(1)))
	mini_shown = Game.depth
	_mini_show(Game.depth)

	# --- Party Information ---
	var pw := UI.window("Party Information", UI.INFO_BG)
	UI.place(pw, 0.0, 0.62, 0.32, 1.0)
	WinLayout.manage(pw, "dungeon", "party")
	desk.add_child(pw)
	party_box = UI.vbox(2)
	UI.window_body(pw).add_child(party_box)

	# --- Messages ---
	var mw := UI.window("Messages")
	UI.place(mw, 0.32, 0.62, 0.75, 1.0)
	WinLayout.manage(mw, "dungeon", "messages")
	desk.add_child(mw)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 14)
	var lbg := StyleBoxFlat.new()
	lbg.bg_color = Color.WHITE
	lbg.set_content_margin_all(4)
	log_label.add_theme_stylebox_override("normal", UI.skinned_or("field", lbg))
	UI.window_body(mw).add_child(log_label)


## The 3D view with fog, water/quicksand, the warning and the Join text (both layouts).
func _build_view(view_frame: Control) -> void:
	var view_bg := ColorRect.new()
	view_bg.color = Color.BLACK
	view_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_frame.add_child(view_bg)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_frame.add_child(svc)
	# Click on a monster figure in the corridor during combat: go after that group.
	svc.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT or not in_combat:
			return
		if m3d == null or not is_instance_valid(m3d) or camera == null:
			return
		var g: int = m3d.call("group_at", mb.position, camera)
		if g >= 0:
			combat.call("select_grp", g)
			svc.accept_event())
	sub = SubViewport.new()
	sub.own_world_3d = true
	svc.add_child(sub)
	# A new SubViewport (on a level change the screen is rebuilt) shows in the first frames
	# a texture that has not been drawn yet, and it changes size when the layout settles:
	# that gave noise and black boxes in one frame. Show it only once it is drawn.
	svc.modulate.a = 0.0
	_reveal_view.call_deferred(svc)
	# The original's picture is 100x100: in fog four FOG tiles (2x2) over the whole thing, and in water
	# or quicksand a strip at the bottom (MODULE3.BAS:1355-1358 and 1449-1460).
	fog_rect = _overlay_rect()
	fog_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	view_frame.add_child(fog_rect)
	floor_rect = _overlay_rect()
	floor_rect.anchor_left = 0.0
	floor_rect.anchor_right = 1.0
	floor_rect.anchor_top = 0.8
	floor_rect.anchor_bottom = 1.0
	view_frame.add_child(floor_rect)
	# HD: fog veil in our own 3D style (drifts slowly across the picture).
	fog_wisps = ColorRect.new()
	fog_wisps.set_anchors_preset(Control.PRESET_FULL_RECT)
	fog_wisps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wm := ShaderMaterial.new()
	wm.shader = load("res://shaders/fog_wisps.gdshader")
	fog_wisps.material = wm
	fog_wisps.visible = false
	view_frame.add_child(fog_wisps)
	# Clear message in the middle of the picture when you are attacked without striking back.
	idle_warn = _ol(UI.label("You are not attacking!\nPress F to fight.", 22), Color(1.0, 0.82, 0.4))
	idle_warn.add_theme_constant_override("outline_size", 7)
	idle_warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	idle_warn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	idle_warn.set_anchors_preset(Control.PRESET_FULL_RECT)
	idle_warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # the 3D view may be small
	idle_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	idle_warn.visible = false
	view_frame.add_child(idle_warn)
	join_note = _ol(UI.label("", 22), Color(0.3, 1.0, 0.3))
	join_note.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	join_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	join_note.add_theme_constant_override("outline_size", 8)
	join_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	join_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	join_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	join_note.set_anchors_preset(Control.PRESET_FULL_RECT)
	join_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	join_note.visible = false
	view_frame.add_child(join_note)


# --- Controller layout --------------------------------------------------------------
## When the controller is used (pad_mode): the 3D picture fills the screen, the party stands as cards
## at the bottom, and the buttons are shown by what they do. The same variables as the normal layout, so
## the rest of the dungeon works unchanged.

const PAD_STRIP := 0.17   # the party strip at the bottom (share of the screen height)
var pad_party: HBoxContainer
var pad_prompts: VBoxContainer
var pad_hint: PanelContainer
var pad_sheet := false
var pad_sheet_ui: PadSheet
var pad_mode := false   # this screen is built with the controller layout
## The immersive dungeon with mouse and keyboard (Display.immersive, Modern UI only): the same full picture and
## cards at the bottom as the controller layout, but keys and clicks instead of controller buttons.
var immersive := false
var full_view := false   # pad_mode or immersive: 3D over the whole screen, the party as cards


## Controller: a window (UI.window) in the controller's dark frame with a gold title instead of
## the original's blue title bar. Replaced by our own pictures once ChatGPT has made them.
func _pad_frame(w: PanelContainer, big: bool = false) -> void:
	# The KortUI graphics: card frame (big/small) and title plate; otherwise the controller's dark panel.
	var pb := PadHud.box("bigmap_frame", 48, [30, 26, 30, 30]) if big else PadHud.box("map_frame", 30, [18, 16, 18, 18])
	if pb == null:
		pb = PadHud.box("panel_dark", 40, [14, 10, 14, 14])
	if pb != null:
		w.add_theme_stylebox_override("panel", pb)
	var bar := w.get_child(0).get_child(0) as PanelContainer
	var tp := PadHud.box2("map_title", 18, 8, [18, 2, 18, 3])
	bar.add_theme_stylebox_override("panel", tp if tp != null else StyleBoxEmpty.new())
	var tl: Label = bar.get_node("Title")
	tl.add_theme_color_override("font_color", Color(1.0, 0.83, 0.42))
	tl.add_theme_font_size_override("font_size", 15)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		UI.window_body(w).add_theme_constant_override(side, 2)


func _build_pad_hud() -> void:
	compact = true
	desk = Control.new()
	desk.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desk)

	# The 3D picture over the whole screen (except the party strip).
	var view_frame := Control.new()
	view_frame.anchor_right = 1.0
	view_frame.anchor_bottom = 1.0 - PAD_STRIP
	view_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	desk.add_child(view_frame)
	_build_view(view_frame)

	# Combat and the chest: the list at the top of the picture, the buttons at the bottom in the middle.
	var mon_frame := PanelContainer.new()
	mon_frame.visible = false
	desk.add_child(mon_frame)
	right_col = mon_frame
	var idle := Label.new()
	idle.name = "Idle"
	mon_frame.add_child(idle)
	chest_panel = UI.vbox(6)
	chest_panel.visible = false
	mon_frame.add_child(chest_panel)
	combat = Combat.new()
	combat.set("log_fn", msg_quiet)
	combat.set("refresh_fn", _refresh_party)
	combat.set("open_fn", _open_from_combat)
	combat.set("teleport_fn", _ask_teleport)
	combat.connect("finished", _on_combat_finished)
	mon_frame.add_child(combat)
	combat.call("make_compact")
	var hd: VBoxContainer = combat.get("header")
	hd.reparent(view_frame)
	hd.anchor_left = 0.28
	hd.anchor_right = 0.72
	hd.offset_top = 10
	hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pr: Label = combat.get("prompt")
	pr.reparent(hd)
	pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ol(pr)
	var tb: PanelContainer = combat.get("trap_box")
	tb.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_ol(combat.get("trap_lbl"))
	_ol(combat.get("status_lbl"), Color(1.0, 0.45, 0.35))
	var bottom := UI.vbox(4)
	bottom.anchor_left = 0.25
	bottom.anchor_right = 0.75
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -10
	bottom.alignment = BoxContainer.ALIGNMENT_END
	view_frame.add_child(bottom)
	(combat.get("footer") as Control).reparent(bottom)
	# The combat buttons (Fight (F) etc.) are hidden: A, Y, B and LT do the same, and it says so at the bottom right.
	# With mouse and keyboard they stay, so you can click them.
	var cbtns := combat.get("buttons") as HFlowContainer
	cbtns.visible = immersive
	if immersive:
		cbtns.alignment = FlowContainer.ALIGNMENT_CENTER
		cbtns.reparent(bottom)
	chest_panel.reparent(view_frame)
	chest_panel.anchor_left = 0.28
	chest_panel.anchor_right = 0.72
	chest_panel.offset_top = 10
	chest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chest_btns = HFlowContainer.new()
	chest_btns.alignment = FlowContainer.ALIGNMENT_CENTER
	chest_btns.add_theme_constant_override("h_separation", 5)
	chest_btns.visible = false
	bottom.add_child(chest_btns)
	# What A does here (stairs, chest, body), in the bottom middle of the picture.
	pad_hint = PadHud.chip()
	var hint_row := UI.hbox(8)
	pad_hint.add_child(hint_row)
	hint_label = _ol(UI.label("", 17), Color(0.95, 0.9, 0.8))
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_row.add_child(hint_label)
	pad_hint.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pad_hint.visible = false
	bottom.add_child(pad_hint)

	# Top left: level, direction and square.
	var loc := PadHud.chip()
	var lp := PadHud.box2("level_plaque", 22, 18, [22, 10, 24, 12])
	if lp != null:
		loc.add_theme_stylebox_override("panel", lp)
	loc.position = Vector2(16, 14)
	view_frame.add_child(loc)
	var lv := UI.vbox(0)
	loc.add_child(lv)
	depth_label = _ol(UI.label("", 17))
	lv.add_child(depth_label)
	facing_label = _ol(UI.label("", 14), Color(0.8, 0.72, 0.57))
	lv.add_child(facing_label)

	# Top right: the minimap.
	map_win = UI.window("Automap (Level %d)" % Game.depth)
	map_win.anchor_left = 1.0
	map_win.anchor_right = 1.0
	map_win.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	map_win.offset_left = -236
	map_win.offset_right = -12
	map_win.offset_top = 12
	map_win.offset_bottom = 248
	_pad_frame(map_win)
	view_frame.add_child(map_win)
	automap = Automap.new()
	automap.set("dungeon", self)
	automap.set("pad_style", true)
	if not immersive:
		automap.set("view_squares", Display.minimap_view)
	automap.set("on_double", _open_big_map)
	UI.window_body(map_win).add_child(UI.expand(automap))
	mini_shown = Game.depth
	_mini_show(Game.depth)

	# Bottom left: the latest messages, without a frame. The right stick scrolls.
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.anchor_top = 1.0
	log_label.anchor_bottom = 1.0
	log_label.offset_left = 16
	log_label.offset_right = 470
	log_label.offset_top = -150
	log_label.offset_bottom = -8
	# With the mouse the log can be scrolled with the wheel.
	log_label.mouse_filter = Control.MOUSE_FILTER_PASS if immersive else Control.MOUSE_FILTER_IGNORE
	log_label.add_theme_font_size_override("normal_font_size", 15)
	log_label.add_theme_color_override("default_color", Color(0.95, 0.9, 0.8))
	log_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	log_label.add_theme_constant_override("outline_size", 5)
	log_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	log_label.get_v_scroll_bar().self_modulate = Color(1, 1, 1, 0)   # no yellow scroll bar in the middle of the picture
	view_frame.add_child(log_label)

	# Bottom right: the buttons.
	pad_prompts = UI.vbox(6)
	pad_prompts.anchor_left = 1.0
	pad_prompts.anchor_right = 1.0
	pad_prompts.anchor_top = 1.0
	pad_prompts.anchor_bottom = 1.0
	pad_prompts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pad_prompts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pad_prompts.offset_right = -14
	pad_prompts.offset_bottom = -10
	pad_prompts.alignment = BoxContainer.ALIGNMENT_END
	pad_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_frame.add_child(pad_prompts)

	# The party strip.
	pad_party = PadHud.strip(desk, PAD_STRIP, _prev_char if immersive else Callable(),
		_next_char if immersive else Callable())
	party_box = UI.vbox(0)   # not used here, but other parts clear it
	if immersive:
		_build_immersive_sheets()
		_pad_update_prompts()
		return

	# Character sheet and bag (L3): the same windows as in the normal layout, in the middle of the screen.
	sheets = Sheets.new()
	sheets.say_fn = msg
	sheets.give_check = func() -> String:
		return "You cannot trade items during combat!" if in_combat else ""
	sheets.changed_fn = _sheet_changed
	sheets.use_fn = _use_entry
	sheets.let_go_fn = _companion_let_go
	add_child(sheets)
	sheets.build()
	# The sheet in the controller's own design: tabs, portrait cards, list and details (PadSheet).
	pad_sheet_ui = PadSheet.new()
	pad_sheet_ui.setup(sheets)
	desk.add_child(pad_sheet_ui)
	pad_sheet_ui.anchor_bottom = 1.0 - PAD_STRIP
	_pad_update_prompts()


## Immersive with mouse and keyboard: the character sheet and the bag are the normal windows (Sheets), which
## can be moved and dragged larger. They are hidden until you press C or B (or click).
func _build_immersive_sheets() -> void:
	sheets = Sheets.new()
	sheets.say_fn = msg
	sheets.give_check = func() -> String:
		return "You cannot trade items during combat!" if in_combat else ""
	sheets.changed_fn = _sheet_changed
	sheets.use_fn = _use_entry
	sheets.let_go_fn = _companion_let_go
	add_child(sheets)
	sheets.build()
	UI.place(sheets.char_win, 0.01, 0.02, 0.27, 1.0 - PAD_STRIP - 0.02)
	WinLayout.manage(sheets.char_win, "dungeon_immersive", "char")
	desk.add_child(sheets.char_win)
	UI.place(sheets.obj_win, 0.73, 0.30, 0.99, 1.0 - PAD_STRIP - 0.02)
	WinLayout.manage(sheets.obj_win, "dungeon_immersive", "objects")
	desk.add_child(sheets.obj_win)
	for w in [sheets.char_win, sheets.obj_win]:
		w.visible = false
		_close_x(w)


## Small ✕ in the window's title bar that hides the window (immersive).
func _close_x(w: PanelContainer) -> void:
	var title_bar: Control = w.get_child(0).get_child(0)
	var x := _mini_btn("✕", func():
		w.visible = false
		_pad_update_prompts())
	x.size_flags_horizontal = Control.SIZE_SHRINK_END
	x.tooltip_text = Lang.t("Luk (Esc)")
	title_bar.add_child(x)


## C: character sheet in/out.
func _imm_toggle_char() -> void:
	if sheets == null:
		return
	sheets.char_win.visible = not sheets.char_win.visible
	if sheets.char_win.visible:
		sheets.refresh()
	_pad_update_prompts()


## B / I: the bag (Objects & Spells, the items tab) in/out.
func _imm_toggle_bag() -> void:
	if sheets == null:
		return
	var show := not sheets.obj_win.visible
	sheets.obj_win.visible = show
	if show:
		sheets.call("_set_otab", "items")
		sheets.refresh()
	_pad_update_prompts()


## Esc in immersive: close the open windows first; otherwise Game Options.
func _imm_escape() -> void:
	if sheets != null and (sheets.char_win.visible or sheets.obj_win.visible):
		sheets.char_win.visible = false
		sheets.obj_win.visible = false
		_pad_update_prompts()
		return
	_open_options()


## V: switch between immersive and the windows (Modern UI only). The fight continues (relayout).
func _toggle_immersive() -> void:
	_immersive_set(not Display.immersive)


func _immersive_set(on: bool) -> void:
	if Display.immersive != on:
		Display.set_immersive(on)
	if immersive != (on and Display.modern and not pad_mode):
		relayout()


## The immersive keys: C character, B/I bag, X Cast/Use, M big map, Esc close/settings.
## true = the key is used. If another window is open (Cast menu, Options), it gets the keys.
func _imm_key(k: InputEventKey) -> bool:
	if k.ctrl_pressed or k.alt_pressed or k.shift_pressed:
		return false
	var o := _overlay()
	if k.keycode == KEY_X and (o == null or o is CastMenu):
		_spell_button()
		return true
	if o != null:
		return false
	match k.keycode:
		KEY_C:
			_imm_toggle_char()
		KEY_B, KEY_I:
			_imm_toggle_bag()
		KEY_M:
			_toggle_big_map()
		KEY_ESCAPE:
			_imm_escape()
		_:
			return false
	return true


## The buttons at the bottom right, by what is happening right now.
func _pad_update_prompts() -> void:
	if pad_prompts == null:
		return
	if immersive:
		_imm_update_prompts()
		return
	var list: Array
	if pad_sheet:
		list = [["B", "Close"], ["LT RT", "Other character"]]
	elif in_combat:
		list = [["A", "Fight"], ["X", "Cast / Use…"], ["LS", "Buffers"], ["Y", "Defend"], ["B", "Clear order"], ["LT", "Target group"]]
		if not (combat.get("join_offer") as Array).is_empty():
			list.push_front(["R3", "Accept join"])
	else:
		list = [["X", "Cast / Use…"], ["LS", "Buffers"], ["Y", "Pick up / Drop"], ["L3", "Character & bag"], ["LB RB", "Side step"],
			["R3", "Join"], ["RS", "Map zoom ◀ ▶"], ["VIEW", "Big map"], ["MENU", "Game Options"]]
	if not pad_sheet and big_map != null and is_instance_valid(big_map) and not big_map.is_queued_for_deletion():
		# The sticks belong to the big map while it is open.
		list = list.filter(func(e): return not e[0] in ["LS", "RS"])
	if list != _guide_list:
		# Something new (combat, chest, the sheet): the guide comes up right away.
		_guide_list = list
		_guide_quiet = GUIDE_WAIT
	PadHud.fill_prompts(pad_prompts, list)


## Immersive: keys and clickable lines at the bottom right.
func _imm_update_prompts() -> void:
	var list: Array
	if in_combat:
		# Fight (F), Defend (G) and Stop (Space) are the fight's own buttons in the bottom middle.
		list = [["X", "Cast / Use…", _spell_button], ["1-4", "Target group", Callable()]]
		if not (combat.get("join_offer") as Array).is_empty():
			list.push_front(["J", "Accept join", func():
				combat.call("accept_join")
				_pad_update_prompts()])
	else:
		list = [["X", "Cast / Use…", _spell_button], ["P", "Pick up", _pickup], ["J", "Join", _ask_join]]
	var cw := sheets != null and sheets.char_win.visible
	var bw := sheets != null and sheets.obj_win.visible
	list.append(["C", "Close character" if cw else "Character", _imm_toggle_char])
	list.append(["B", "Close bag" if bw else "Bag", _imm_toggle_bag])
	list.append(["M", "Big map", _toggle_big_map])
	list.append(["Esc", "Game Options", _imm_escape])
	if not in_combat:
		list.append(["V", "Windowed view", _toggle_immersive])
	PadHud.fill_key_prompts(pad_prompts, list)

## The button guide fades out while the party walks or turns, and back in after GUIDE_WAIT seconds
## of calm (Display.pad_guide "auto"). "always" = always shown, "off" = never.
const GUIDE_WAIT := 2.0
var _guide_quiet := GUIDE_WAIT
var _guide_list: Array = []


func _pad_guide_tick(delta: float) -> void:
	# Immersive with mouse and keyboard: the key list can be clicked and is always shown.
	if pad_prompts == null or immersive:
		return
	var target := 1.0
	match Display.pad_guide:
		"off":
			target = 0.0
		"auto":
			if moving:
				_guide_quiet = 0.0
			else:
				_guide_quiet += delta
			target = 1.0 if _guide_quiet >= GUIDE_WAIT else 0.0
	var a := pad_prompts.modulate.a
	# Quickly out (0.15 s), calmly in (0.4 s).
	pad_prompts.modulate.a = move_toward(a, target, delta * (7.0 if target < a else 2.5))


## Clear the hint (combat begins). In the controller layout the chip must go too, otherwise an empty
## box stays below the monsters, for example when the fight starts on a square with a chest ("A: open the chest").
func _clear_hint() -> void:
	hint_label.text = ""
	if pad_hint != null:
		pad_hint.visible = false


## What A (or Y) does on this square, in the controller's words.
func _pad_hint_text() -> String:
	var p := Game.pos
	var bodies := Game.bodies_at(Game.depth, p)
	if not bodies.is_empty():
		return Lang.t("Y: saml op (%s)") % ", ".join(bodies)
	if _pad_chest_first():
		return Lang.t("A: kast Åbningsformular") if _pad_can_unlock() else Lang.t("A: åbn kisten")
	if level["up"].has(p):
		return Lang.t("A: gå op%s") % (Lang.t(" til byen") if Game.depth == 1 else "")
	if level["down"].has(p):
		return Lang.t("A: gå ned")
	if Levels.flags(level, p) & Levels.CHUTE and Game.depth < DB.MAX_DEPTH:
		return Lang.t("A: tag faldskakten")
	if _carrying() != "":
		return Lang.t("Y: læg %s fra") % _carrying()
	return ""


## The party as cards in the strip at the bottom.
func _refresh_pad_party() -> void:
	if sheets != null:
		if in_combat:
			sheets.refresh_char()
		else:
			sheets.refresh()
	UI.clear(pad_party)
	for i in Game.party.size():
		var c: Dictionary = Game.party[i]
		var line := PadHud.hp_line(c)
		var lc := PadHud.DIM
		if in_combat and c["alive"]:
			line = _pad_order_text(i)
			lc = Color(1.0, 0.48, 0.36) if line == Lang.t("Ingen ordre!") else Color(0.62, 0.85, 0.54)
		# Immersive: a click on the selected character opens the character sheet.
		var pick: Callable = _card_click.bind(i) if immersive else _pick_char.bind(i)
		pad_party.add_child(PadHud.card(c, i == Game.active, line, lc, pick))
	PadHud.center_cards(pad_party)
	_pad_update_prompts()


func _card_click(i: int) -> void:
	if i == Game.active:
		_imm_toggle_char()
	else:
		_pick_char(i)


func _pad_order_text(i: int) -> String:
	var m := String(combat.call("mode_of", i))
	if m == "fight":
		return Lang.t("Kamp")
	if m == "defend":
		return Lang.t("Forsvar")
	if m.begins_with("spell:"):
		var sid := m.substr(6)
		if DB.SPELLS.has(sid):
			return String(DB.SPELLS[sid]["name"])
		if DB.SPELLS.has(int(sid)):
			return String(DB.SPELLS[int(sid)]["name"])
	if m != "none" and m != "":
		return m.capitalize()
	return Lang.t("Ingen ordre!")


## L3: character sheet and bag in/out (the controller then controls the windows).
func _pad_toggle_sheet() -> void:
	pad_sheet = not pad_sheet
	pad_hint.visible = not pad_sheet and hint_label.text != "" and not in_combat
	pad_prompts.visible = not pad_sheet
	if pad_sheet:
		pad_sheet_ui.open()
	else:
		pad_sheet_ui.close()
	_pad_update_prompts()


# --- The buffer wheel (controller layout) ------------------------------------------------
## Left stick: the wheel with the selected character's buffers opens when the stick is pushed. The stick
## points, and when it is released the buffer is used. B cancels. X opens the Cast/Use menu.
## You walk with the D-pad; the left stick is only used for the wheel (as Christian wanted).

var wheel: BufferWheel
var _wheel_block := false   # after B: the wheel only opens again once the stick has been in the middle


func _wheel_tick(_delta: float) -> void:
	if not pad_mode or not Pad.active:
		return
	var v := Vector2(Input.get_joy_axis(_pad_dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(_pad_dev, JOY_AXIS_LEFT_Y))
	if wheel == null and big_map != null and is_instance_valid(big_map):
		# The big map has the left stick (_pad_cross). Closed with the stick pushed: no wheel until it has been let go.
		_wheel_block = true
		return
	if wheel == null:
		if v.length() < 0.3:
			_wheel_block = false
		elif v.length() >= 0.6 and not _wheel_block and not Game.party.is_empty() and _overlay() == null:
			_wheel_open()
			wheel.set_dir(v)
		return
	if v.length() < 0.3:
		# The stick released: use the buffer it pointed at (empty slot = nothing).
		var n := wheel.chosen()
		_wheel_close()
		if n >= 0:
			_hotkey(n)
		return
	wheel.set_dir(v)


func _wheel_open() -> void:
	wheel = BufferWheel.new()
	wheel.setup(Game.active_char(), Game.hotkeys())
	add_child(wheel)
	pad_hint.visible = false


func _wheel_close() -> void:
	if wheel != null:
		wheel.queue_free()
		wheel = null
		pad_hint.visible = hint_label.text != "" and not in_combat


## X released, B, D-pad and sticks while the wheel is open. true = the event is used.
func _wheel_event(event: InputEvent) -> bool:
	var b := event as InputEventJoypadButton
	var mo := event as InputEventJoypadMotion
	if wheel == null:
		# The left stick no longer walks; it opens the wheel (_wheel_tick).
		return mo != null and mo.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y] and _overlay() == null
	if b != null and b.pressed:
		match b.button_index:
			JOY_BUTTON_B:
				_wheel_block = true
				_wheel_close()
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP:
				wheel.step(-1)
			JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN:
				wheel.step(1)
		return true
	# The sticks control the wheel, not the party.
	return mo != null and mo.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]


## With the character sheet open: B/L3 closes, LT/RT changes character. The rest controls the windows.
func _pad_sheet_event(event: InputEvent) -> bool:
	if pad_sheet_ui.busy():
		return false
	var b := event as InputEventJoypadButton
	if b != null and b.pressed and b.button_index in [JOY_BUTTON_B, JOY_BUTTON_LEFT_STICK]:
		_pad_toggle_sheet()
		return true
	if pad_sheet_ui.handle(event):
		return true
	var mo := event as InputEventJoypadMotion
	if mo != null and mo.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if bool(_trig.get(mo.axis, false)):
			return true
		_trig[mo.axis] = true
		if mo.axis == JOY_AXIS_TRIGGER_LEFT:
			_prev_char()
		else:
			_next_char()
		pad_sheet_ui.refresh()
		pad_sheet_ui.focus_first()
		return true
	return false


## main.gd: with the sheet open the bag is highlighted first.
func pad_first() -> Control:
	if pad_sheet:
		return pad_sheet_ui.first_focus()
	return null


## main.gd: rebuild the dungeon in the other layout (same place, the messages and combat are kept).
func relayout() -> void:
	if in_combat and combat.visible:
		_carry_combat = {"snap": combat.call("snapshot"), "room_key": room_key}
		(combat.get("timer") as Timer).stop()
		combat.visible = false
	UI.crossfade(get_tree())
	Game.save_game()
	Game.goto.call_deferred("dungeon", {"keep_log": true})


## Not in the middle of a step or a Walk here trip, and not with the big map open.
func can_relayout() -> bool:
	return not moving and walk_path.is_empty() and not pad_sheet \
		and (big_map == null or not is_instance_valid(big_map))


var map_win: PanelContainer
var mini_shown := 0


## Small, flat buttons for the minimap's title bar.
func _mini_btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	var st := StyleBoxEmpty.new()
	st.content_margin_left = 4
	st.content_margin_right = 4
	for n in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(n, st)
	for n in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(n, UI.SKIN_TITLE if UI.skinned else Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color(1, 0.85, 0.1))
	b.custom_minimum_size = Vector2(18, 14)
	b.pressed.connect(cb)
	return b


## The minimap's level: d = the level shown (the one you stand on follows along when you change).
func _mini_show(d: int) -> void:
	automap.set("show_depth", 0 if d == Game.depth else d)
	automap.set("plotted_level", -1)
	automap.queue_redraw()
	mini_shown = d
	UI.set_window_title(map_win, "Automap (Level %d)" % d)


## ▲/▼: previous/next level among those the party has been on.
func _mini_level(delta: int) -> void:
	var levels := []
	for d in range(1, DB.MAX_DEPTH + 1):
		if d == Game.depth or not Game.explored_for(d).is_empty():
			levels.append(d)
	var cur := int(automap.get("show_depth"))
	if cur <= 0:
		cur = Game.depth
	var i := clampi(levels.find(cur) + delta, 0, levels.size() - 1)
	_mini_show(int(levels[i]))
var map_big := false
var desk: Control
var view_win: PanelContainer
var tool_label: Label


## Classic: the original's toolbar at the top, buttons on the left, gold and experience on the right.
func _build_toolbar() -> void:
	var tbar := UI.yellow_panel()
	tbar.anchor_right = 1.0
	tbar.offset_bottom = 36
	add_child(tbar)
	var bh := UI.hbox(4)
	tbar.add_child(bh)
	for t in [["Manual", func(): ManualDialog.open(self)], ["Join", _ask_join],
			["Game Options", func(): _open_options()]]:
		var tb := UI.button(t[0], t[1])
		tb.add_theme_font_size_override("font_size", 12)
		bh.add_child(tb)
	depth_label = UI.label("", 12, UI.DIM)
	depth_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(depth_label)
	tool_label = UI.label("", 12)
	tool_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tool_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(tool_label)


## Classic: the toolbar's text and the window title "Dungeon (name)" as in the original.
func _update_classic() -> void:
	if UI.skinned or Game.party.is_empty():
		return
	var c: Dictionary = Game.active_char()
	if not c.has("name"):
		return
	if view_win != null:
		var tl := view_win.find_child("Title", true, false) as Label
		if tl != null:
			tl.text = "Dungeon (%s)" % c["name"]
	if tool_label != null:
		var need := Game.xp_needed(c) - int(c["xp"])
		var line2 := "You need %d more experience for level %d." % [need, int(c["level"]) + 1]
		if need <= 0:
			line2 = "You are Pinned." if Game.is_pinned(c) else "You have enough experience to make a level."
		tool_label.text = "You have a total of %s Gold.\n%s" % [Game.fmt(int(c["gold"]) + int(c["bank_gold"])), line2]


func _toggle_map() -> void:
	map_big = not map_big
	if map_big:
		UI.place(map_win, 0.2, 0.05, 0.8, 0.95)
	else:
		UI.place(map_win, 0.75, 0.0, 1.0, 0.42)
		WinLayout.restore(map_win)
	_redraw_maps()


## New line in the message window, with MESSAGE.WAV, like the original's sub085B. The combat lines
## do not go that way in the original, so they are silent (msg_quiet).
func msg(text: String) -> void:
	_log_add(Lang.msg(text))
	Sound.ding()


func msg_quiet(text: String) -> void:
	_log_add(Lang.msg(text))


## The controller layout has the log directly on the 3D picture: the dark colours (made for the light
## window) become light, so they can be read.
func _log_look(t: String) -> String:
	if full_view:
		for k in PAD_LOG_COLS:
			t = t.replace(k, String(PAD_LOG_COLS[k]))
	return t


const PAD_LOG_COLS := {"#000080": "#9fc0ff", "#0000a0": "#9fc0ff", "#0000c0": "#ffd75e", "#606060": "#c8b89a",
	"#808000": "#e8d060", "#008000": "#8fe08f", "#800000": "#ff8a7a"}


func _log_add(t: String) -> void:
	log_label.append_text(_log_look(t) + "\n")
	_log_hist.append(t)
	if _log_hist.size() > LOG_KEEP:
		_log_hist = _log_hist.slice(_log_hist.size() - LOG_KEEP)


func _refresh_party() -> void:
	if full_view:
		_refresh_pad_party()
		return
	_update_classic()
	if sheets != null:
		if in_combat:
			sheets.refresh_char()
		else:
			sheets.refresh()
	UI.clear(party_box)
	var head := UI.hbox(4)
	party_box.add_child(head)
	for h in [["Name", 0], ["Exp", 42], ["Hits", 62], ["Mana" if Lang.lang() == "da" else "Spells", 46], ["Status", 62], ["Option", 52]]:
		var l := UI.label(h[0], 13)
		if int(h[1]) == 0:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			l.custom_minimum_size.x = h[1]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(l)
	for i in Game.party.size():
		var c: Dictionary = Game.party[i]
		var row := UI.hbox(4)
		party_box.add_child(row)
		var nb := Button.new()
		nb.text = String(c["name"])
		nb.flat = true
		nb.clip_text = true
		nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nb.focus_mode = Control.FOCUS_NONE
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.add_theme_font_size_override("font_size", 14)
		var ncol := UI.GOOD if i == Game.active else UI.TEXT
		for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
			nb.add_theme_color_override(cn, ncol)
		nb.pressed.connect(_pick_char.bind(i))
		ItemDrag.make_party_name(nb, i, msg, _refresh_party, func() -> String:
			return "You cannot trade items during combat!" if in_combat else "")
		row.add_child(nb)
		var tag: Array = Game.level_tag(c)
		var tl := UI.label(String(tag[0]), 13, tag[1])
		tl.custom_minimum_size.x = 42
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.clip_text = true
		tl.tooltip_text = String(tag[2])
		tl.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(tl)
		var st := Game.status_text(c)
		var cells := [["%d/%d" % [c["hp"], c["max_hp"]], 62, UI.hp_color(c)], [str(c["mp"]), 46, UI.MANA],
			[st, 62, UI.MANA if st == "OK" else UI.BAD], [_mode_text(c), 52, UI.GOLD]]
		for cell in cells:
			var l := UI.label(cell[0], 14, cell[2])
			l.custom_minimum_size.x = cell[1]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			row.add_child(l)
	for m in Game.party.reduce(func(acc, pc): return acc + pc.get("companions", []), []):
		party_box.add_child(UI.row("   " + String(m["name"]), "%d/%d" % [m["hp"], m["max_hp"]], 13, UI.DIM))


## Game Options in the dungeon: switching Modern UI redraws the dungeon right away (after the fight
## if you are in combat), in the same place and with the messages kept.
var _ui_pending := false
## A fight that must continue after a change of look (set right before the screen is rebuilt).
static var _carry_combat := {}


func _open_options() -> void:
	# The controller and the immersive layout have no Exit button of their own.
	var d := OptionsDialog.open(self, false, Callable(), _ask_exit if pad_mode or immersive else Callable())
	d.on_ui = _ui_set
	d.on_immersive = _immersive_set


## F8 (main.gd): change the look. In combat the change is remembered until afterwards (another press cancels it).
func toggle_modern() -> void:
	var now := Display.modern != _ui_pending
	_ui_set(not now)


## Switch to `on`. The look only changes when the screen is redrawn, so you never see a
## mix of old and new; in combat it happens when the fight is over.
func _ui_set(on: bool) -> void:
	_ui_pending = false
	if on == Display.modern:
		return
	# The fight continues on the new screen: the same monsters, the same state (relayout).
	Display.set_modern(on)
	relayout()


func _pick_char(i: int) -> void:
	Game.active = i
	sheets.refresh()
	_refresh_party()
	_update_hotkeys()
	_show_chest()
	if in_combat:
		combat.call("_show_actions")


func _sheet_changed() -> void:
	if pad_sheet_ui != null:
		pad_sheet_ui.update()
	_refresh_party()
	_update_hotkeys()


## Use a potion or cast a spell: in combat it is queued for the next round.
func _use_entry(e: Dictionary) -> void:
	if in_combat:
		combat.call("queue_entry", e)
	else:
		if String(e["kind"]) == "item":
			_use_item(e)
			return
		if String(e["kind"]) == "spell" and String(DB.SPELLS[String(e["id"])].get("type", "")) in ["teleport", "displace"]:
			_ask_teleport(e)
			return
		if String(e["kind"]) == "spell" and String(DB.SPELLS[String(e["id"])].get("type", "")) in ["soul_search", "retrieve_soul"]:
			_ask_soul(e)
			return
		var t := Game.cast_outside(e)
		_after_cast(t)
		return
	sheets.refresh()
	_refresh_party()
	_update_hotkeys()


func _after_cast(t: String) -> void:
	if Game.party_dead():
		msg(t)
		_wiped()
		return
	if Game.pending_warp:
		Game.finish_warp(t)
		return
	if t != "":
		msg(t)
	Game.save_game()
	# Charm of Opening may have unlocked the chest: show the chest again with the new state.
	if chest_panel.visible:
		_show_chest()
	sheets.refresh()
	_refresh_party()
	_update_hotkeys()


## Use an item with a spell outside combat: no spell points, the item's level, one charge.
func _use_item(e: Dictionary) -> void:
	var c: Dictionary = Game.party[int(e["m"])]
	var id := String(e["id"])
	var slot := String(e.get("slot", ""))
	# k: the slot in the bag for the exact copy that was chosen (its charges are used).
	var k := int(e.get("k", -1))
	var prob := Game.item_use_problem(c, id, slot, k)
	if prob != "":
		msg(prob)
		return
	var sid := Game.item_spell(id)
	var e2 := {"m": int(e["m"]), "kind": "spell", "id": sid, "item": id, "slot": slot, "k": k,
		"lvl": Game.item_cast_level(c, id)}
	var t := String(DB.SPELLS[sid].get("type", ""))
	if t in ["teleport", "displace"]:
		_ask_teleport(e2)
	elif t in ["soul_search", "retrieve_soul"]:
		_ask_soul(e2)
	elif t in ["dmg_one", "dmg_all", "banish", "charm"]:
		msg("There is nothing here to use it on.")
	else:
		_after_cast(Game.item_cast(e2, func(): return Game.cast_outside(e2)))


## Cast via an item (free, one charge) or as an ordinary spell.
func _cast_via(e: Dictionary, f: Callable) -> String:
	if e.has("item"):
		return Game.item_cast(e, f)
	return String(f.call())


## Ask to Join: a character in the same area joins the party (also a dead one waiting
## to say yes to a resurrection).
func _ask_join() -> void:
	if in_combat:
		msg("[color=#c00000]Cannot do that while monsters are in the area![/color]")
		return
	if Game.party.size() >= Game.MAX_PARTY:
		msg("Your party is too full!")
		return
	var names := Game.joinable_here(level)
	if names.is_empty():
		msg("There is nobody here to join.")
		return
	var dlg := AcceptDialog.new()
	dlg.title = "Ask to Join"
	var vb := VBoxContainer.new()
	vb.add_child(UI.label("Character's Name?", 15))
	var opt := OptionButton.new()
	for nm in names:
		opt.add_item(String(nm))
	vb.add_child(opt)
	var pw := LineEdit.new()
	pw.secret = true
	pw.placeholder_text = "Enter Password"
	vb.add_child(pw)
	dlg.add_child(vb)
	dlg.add_cancel_button("Cancel")
	add_child(dlg)
	dlg.confirmed.connect(func():
		var nm := String(names[opt.selected])
		var code := pw.text
		dlg.queue_free()
		_join_named(nm, code))
	dlg.canceled.connect(dlg.queue_free)
	UI.popup_dialog(dlg)


## R3 with a controller: the same Ask to Join as a list, and the password is typed on the on-screen keyboard.
func _pad_join() -> void:
	if in_combat:
		msg("[color=#c00000]Cannot do that while monsters are in the area![/color]")
		return
	if Game.party.size() >= Game.MAX_PARTY:
		msg("Your party is too full!")
		return
	var names := Game.joinable_here(level)
	if names.is_empty():
		msg("There is nobody here to join.")
		return
	add_child(PadJoin.make(names, _pad_join_one, Callable(), true))


func _pad_join_one(nm: String, pw: String) -> String:
	if not Game.check_pw(Game.roster[nm], pw):
		return Lang.t("Forkert adgangskode!")
	for ch in get_children():
		if ch is PadJoin:
			ch.queue_free()
	_join_named(nm, pw)
	return ""


func _join_named(nm: String, code: String) -> void:
	var c: Dictionary = Game.roster[nm]
	if not Game.check_pw(c, code):
		msg("Incorrect Password!")
		return
	if not c["alive"] and not Game.pending_raise(c).is_empty():
		var d := ConfirmationDialog.new()
		d.title = "RAISE"
		var r := Game.pending_raise(c)
		d.dialog_text = "\"%s\" has initiated a raise on \"%s\".\nChance of success is %d%%.\nDoes \"%s\" accept?" % [
			r.get("by", "?"), nm, 0 if Game.death_cause(c) == "rock" else int(r.get("chance", 0)), nm]
		d.ok_button_text = "Yes"
		d.cancel_button_text = "No"
		d.confirmed.connect(func():
			d.queue_free()
			var txt := Game.answer_raise(c, true)
			msg(txt)
			if c["alive"]:
				Sound.play("RAISE")
				_finish_join(nm, code))
		d.canceled.connect(d.queue_free)
		add_child(d)
		UI.popup_dialog(d)
		return
	_finish_join(nm, code)


func _finish_join(nm: String, code: String) -> void:
	var why := Game.join_here(nm, code)
	if why != "":
		msg(why)
	_refresh_party()
	_update_labels()


## Soul Search ("Locate Who?") and Retrieve Soul ("Fetch Who?").
func _ask_soul(e: Dictionary) -> void:
	var sp: Dictionary = DB.SPELLS[String(e["id"])]
	var fetch := String(sp["type"]) == "retrieve_soul"
	var names := Game.soul_names(Game.party[int(e["m"])], fetch)
	if names.is_empty():
		msg("There is nobody to %s." % ("fetch" if fetch else "locate"))
		return
	var dlg := AcceptDialog.new()
	dlg.title = "Cast \"%s\"" % sp["name"]
	var vb := VBoxContainer.new()
	vb.add_child(UI.label("Fetch Who?" if fetch else "Locate Who?", 15))
	var opt := OptionButton.new()
	for nm in names:
		opt.add_item(String(nm))
	vb.add_child(opt)
	dlg.add_child(vb)
	dlg.add_cancel_button("Cancel")
	add_child(dlg)
	dlg.confirmed.connect(func():
		var nm := String(names[opt.selected])
		dlg.queue_free()
		_after_cast(_cast_via(e, func(): return Game.soul_search(e, nm))))
	dlg.canceled.connect(dlg.queue_free)
	UI.popup_dialog(dlg)


## Teleport: "Right,Fwds,Down(max 3)" – Displacement: "Right, Forwards" (MAINMOD2.BAS:1120, 1138).
func _ask_teleport(e: Dictionary) -> void:
	var sp: Dictionary = DB.SPELLS[String(e["id"])]
	var deep := String(sp["type"]) == "teleport"
	var dlg := AcceptDialog.new()
	dlg.title = "Cast \"%s\"" % sp["name"]
	dlg.ok_button_text = "OK"
	var vb := VBoxContainer.new()
	vb.add_child(UI.label("Enter coords as follows (using +/-):\n" + (
		"Right,Fwds,Down(max 3)(ie -3,+2,-1)" if deep else "Right, Forwards (ie +3,-2)"), 15))
	var ed := LineEdit.new()
	ed.custom_minimum_size.x = 260
	vb.add_child(ed)
	dlg.add_child(vb)
	dlg.add_cancel_button("Cancel")
	add_child(dlg)
	var go := func():
		var n := []
		for part in ed.text.split(","):
			n.append(int(part.strip_edges().trim_prefix("+")))
		dlg.queue_free()
		if n.size() < 2:
			return
		_after_cast(_cast_via(e, func(): return Game.cast_teleport(e, int(n[0]), int(n[1]), int(n[2]) if n.size() > 2 else 0)))
	dlg.confirmed.connect(go)
	ed.text_submitted.connect(func(_t): dlg.hide(); go.call())
	dlg.canceled.connect(dlg.queue_free)
	UI.popup_dialog(dlg)
	ed.grab_focus()


func _update_labels() -> void:
	if stairs_btn != null:
		stairs_btn.disabled = not (level["up"].has(Game.pos) or level["down"].has(Game.pos)
			or (Levels.flags(level, Game.pos) & Levels.CHUTE and Game.depth < DB.MAX_DEPTH))
	# Lost: what you do not know is not shown.
	var lost := Game.lost_of(Game.lost_leader()) if not Game.party.is_empty() else {"l": false, "p": false, "f": false}
	var lv_txt := "?" if bool(lost["l"]) else str(Game.depth)
	depth_label.text = Lang.t("Niveau %s af %d") % [lv_txt, DB.MAX_DEPTH]
	if level["mordor"]:
		# The same coordinates as the original shows: x,y,level (y is counted north from 1).
		var xy := "?,?" if bool(lost["p"]) else "%d,%d" % [Game.pos.x + 1, int(level["h"]) - Game.pos.y]
		var fc := "?" if bool(lost["f"]) else Lang.t(Game.DIR_NAMES[Game.facing])
		facing_label.text = "%s,%s %s [ %d ]" % [xy, lv_txt, fc, Game.party.size()]
	else:
		facing_label.text = Lang.t("Retning: %s    Position: %d, %d") % [
			Lang.t(Game.DIR_NAMES[Game.facing]), Game.pos.x, Game.pos.y]
	var p := Game.pos
	var hint := ""
	if level["up"].has(p) and not UI.skinned:
		hint = Lang.t("Der er trapper op her.")   # the original's wording
	elif level["down"].has(p) and not UI.skinned:
		hint = Lang.t("Der er trapper ned her.")
	elif level["up"].has(p):
		hint = Lang.t("Trapper op. Tryk Mellemrum for at gå op%s.") % (
			Lang.t(" til byen") if Game.depth == 1 else "")
	elif level["down"].has(p):
		hint = Lang.t("Trapper ned. Tryk Mellemrum for at gå dybere.")
	elif Levels.flags(level, p) & Levels.CHUTE and Game.depth < DB.MAX_DEPTH:
		hint = Lang.t("En faldskakt. Tryk Mellemrum for at tage den.")
	elif _chest_here():
		hint = Lang.t("En kiste! Tryk O for at åbne den.")
	var bodies := Game.bodies_at(Game.depth, p)
	if not bodies.is_empty():
		hint = (Lang.t("Der ligger et lig her: %s. Tryk P for at samle op.") if bodies.size() == 1
			else Lang.t("Der ligger lig her: %s. Tryk P for at samle op.")) % ", ".join(bodies)
	if pad_mode:
		hint = _pad_hint_text()
	if full_view:
		pad_hint.visible = hint != "" and not in_combat
	hint_label.text = hint
	_redraw_maps()


# --- Movement ---------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad_event(event)
		return
	var k := event as InputEventKey
	# A press on a key or mouse button stops "Walk here".
	if not walk_path.is_empty() and ((k != null and k.pressed and not k.echo) \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)):
		_walk_stop("")
	if k == null or not k.pressed:
		return
	if k.keycode == KEY_ESCAPE and big_map != null and is_instance_valid(big_map):
		_close_big_map()
		get_viewport().set_input_as_handled()
		return
	# A list on top (the Cast menu, who joins) has the keyboard: the arrows pick in the list and
	# must not walk the party around behind it.
	var over := _overlay()
	if over is CastMenu or over is PadJoin:
		return
	if immersive and not k.echo and _imm_key(k):
		get_viewport().set_input_as_handled()
		return
	# The F keys and Ctrl+letter change tabs, as in the original.
	if sheets != null and not k.echo and sheets.handle_key(k):
		get_viewport().set_input_as_handled()
		return
	if k.ctrl_pressed or k.alt_pressed:
		return
	# During combat the arrow keys still work: walking is trying to flee.
	if moving:
		return
	var action := Callable()
	match k.keycode:
		KEY_W, KEY_UP:
			action = _step.bind(0)
		KEY_S, KEY_DOWN:
			action = _step.bind(2)
		KEY_A, KEY_LEFT:
			action = _turn.bind(-1)
		KEY_D, KEY_RIGHT:
			action = _turn.bind(1)
		KEY_Q:
			action = _step.bind(3)
		KEY_E:
			action = _step.bind(1)
		KEY_SPACE:
			# Space: stop fighting (in combat), otherwise action (stairs).
			action = (func(): combat.call("set_mode", Game.active, "none")) if in_combat else _interact
		KEY_ENTER:
			if not in_combat:
				action = _interact
		KEY_T:
			# T takes the stairs or the chute, also in the middle of a fight (as in the original).
			action = _interact
		KEY_P:
			action = _pickup
		KEY_V:
			# V: the immersive dungeon on and off (only Modern UI with mouse and keyboard).
			if Display.modern and not pad_mode and _overlay() == null:
				action = _toggle_immersive
		KEY_L:
			action = _drop_body
		KEY_N:
			action = _prev_char if k.shift_pressed else _next_char
		KEY_J:
			if in_combat:
				action = func():
					combat.call("accept_join")
					_pad_update_prompts()
			elif immersive:
				action = _ask_join
		KEY_F:
			if in_combat:
				action = _fight_button
		KEY_G:
			# Defend. It was D, but D also turns right, so turning made the character stop attacking.
			if in_combat:
				action = func(): combat.call("set_mode", Game.active, "defend")
		KEY_O:
			if _chest_here():
				action = _open_key
	# Shift+1-9/0 = the selected character's buffers (MAINMOD2.BAS:4138-4158). Outside combat the
	# numbers also work without Shift. In combat 1-4 picks the monster group (MAINMOD2.BAS:4131-4136); you can
	# also click the monster or its line.
	if k.keycode >= KEY_0 and k.keycode <= KEY_9:
		var n := int(k.keycode - KEY_0)
		var slot := 9 if n == 0 else n - 1
		if k.shift_pressed or not in_combat:
			action = _hotkey.bind(slot)
		elif n >= 1 and n <= 4:
			action = func(): combat.call("select_group", n - 1)
	if action.is_valid():
		# Highlight first; the action can change the screen and remove us from the tree.
		get_viewport().set_input_as_handled()
		action.call()


## The big map (double-click the small one): can be scrolled, zoomed and show all the levels
## the party has been on. The game keeps running behind it; Esc or Close closes it.
var big_map: Control
var big_am: Control


## Exit (like the original's q): back to the main menu if there are no monsters in the area.
## The character stays where it is and continues from here next time.
func _ask_exit() -> void:
	if in_combat:
		msg("[color=#c00000]Cannot exit while monsters are in the area![/color]")
		return
	var d := ConfirmationDialog.new()
	d.title = "EXIT"
	d.dialog_text = "Exit to Main Menu?"
	d.ok_button_text = Lang.t("Ja")
	d.cancel_button_text = Lang.t("Nej")
	d.confirmed.connect(func():
		# The dungeon goes on behind the question: a companion may have turned on the party meanwhile.
		if in_combat:
			msg("[color=#c00000]Cannot exit while monsters are in the area![/color]")
			d.queue_free()
			return
		Game.end_session()
		Game.goto("title", {}))
	d.canceled.connect(d.queue_free)
	add_child(d)
	UI.popup_dialog(d)


func _redraw_maps() -> void:
	automap.queue_redraw()
	if map_win != null and int(automap.get("show_depth")) <= 0 and mini_shown != Game.depth:
		_mini_show(Game.depth)
	if big_am != null and is_instance_valid(big_am):
		big_am.queue_redraw()
		# If the big map shows the level you are on, it follows where you walk.
		if int(big_am.get("show_depth")) == Game.depth:
			if pad_mode:
				# The party moved: away with the crosshair, it starts from the party again.
				big_am.call("set_cross", Vector2i(-1, -1))
			# Lost: the map stays where it is, so it does not give away where the party goes.
			if not big_am.call("_lost"):
				_center_big_map()


var big_scroll: ScrollContainer
var stairs_btn: Button


func _center_big_map() -> void:
	if big_scroll == null or not is_instance_valid(big_scroll) or big_am == null:
		return
	var c := float(big_am.get("cell"))
	# Lost: the middle of the level, so the map does not give away where the party stands.
	var at := Vector2(int(level["w"]), int(level["h"])) / 2.0 if big_am.call("_lost") else Vector2(Game.pos)
	big_scroll.scroll_horizontal = int(26.0 + at.x * c - big_scroll.size.x / 2.0)
	big_scroll.scroll_vertical = int(26.0 + at.y * c - big_scroll.size.y / 2.0)


func _toggle_big_map() -> void:
	if big_map != null and is_instance_valid(big_map):
		_close_big_map()
	else:
		_open_big_map()


## The big map is closed: the ordinary minimap comes back.
func _close_big_map() -> void:
	Game.big_map_on = false
	if big_map != null and is_instance_valid(big_map):
		big_map.queue_free()


func _big_map_gone(w: Control) -> void:
	if big_map != w:
		return
	big_map = null
	big_am = null
	big_scroll = null
	if map_win != null and is_instance_valid(map_win):
		map_win.visible = true
		automap.queue_redraw()
	_pad_update_prompts()


var _bm_step: Callable
var _bm_show: Callable
var _bm_zoom: Callable


## Controller with the big map open: LB/RB level, LT/RT zoom, Y the current one, B closes.
## The sticks: _pad_cross and _pad_pan_big_map. true = the button is used.
func _pad_big_map(event: InputEvent) -> bool:
	if not pad_mode or big_map == null or not is_instance_valid(big_map):
		return false
	var b := event as InputEventJoypadButton
	if b != null and b.pressed:
		match b.button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				_bm_step.call(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_bm_step.call(1)
			JOY_BUTTON_Y:
				_bm_show.call(Game.depth)
				big_am.call("set_cross", Vector2i(-1, -1))
				_center_big_map.call_deferred()
			JOY_BUTTON_B, JOY_BUTTON_BACK:
				_close_big_map()
			_:
				return false
		return true
	var mo := event as InputEventJoypadMotion
	if mo != null and mo.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if mo.axis_value < 0.5:
			_trig[mo.axis] = false
		elif not bool(_trig.get(mo.axis, false)):
			_trig[mo.axis] = true
			_bm_zoom.call(0.8 if mo.axis == JOY_AXIS_TRIGGER_LEFT else 1.25)
		return true
	return mo != null and mo.axis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]


var _cross_wait := 0.0
var _cross_run := 0


## The left stick moves a crosshair over the big map, one square at a time and faster when the stick is held.
## It shows the square's coordinates and what the party knows about it (called every frame).
func _pad_cross(delta: float) -> void:
	if not pad_mode or not Pad.active or big_am == null or not is_instance_valid(big_am) \
			or wheel != null or _overlay() != null:
		return
	var v := Vector2(Input.get_joy_axis(_pad_dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(_pad_dev, JOY_AXIS_LEFT_Y))
	if v.length() < 0.5:
		_cross_wait = 0.0
		_cross_run = 0
		return
	_cross_wait -= delta
	if _cross_wait > 0.0:
		return
	_cross_wait = 0.28 if _cross_run == 0 else (0.12 if _cross_run < 6 else 0.06)
	_cross_run += 1
	var g: Dictionary = big_am.get("_grid")
	if g.is_empty():
		return
	var far := Vector2i(int(g["w"]) - 1, int(g["h"]) - 1)
	var c: Vector2i = big_am.get("cross")
	if c.x < 0:
		# From the party, but from the middle of the level when lost: the map must not tell where you stand.
		c = far / 2 if big_am.call("_lost") else Game.pos
	# The eight directions: a slanted push moves both ways.
	var u := v.normalized()
	c += Vector2i(int(signf(u.x)) if absf(u.x) > 0.38 else 0, int(signf(u.y)) if absf(u.y) > 0.38 else 0)
	c = c.clamp(Vector2i.ZERO, far)
	big_am.call("set_cross", c)
	# Keep the crosshair and a couple of squares around it in view.
	var cs := float(g["cs"])
	var tl := (g["origin"] as Vector2) + Vector2(c) * cs
	var pad := minf(cs * 2.0, minf(big_scroll.size.x, big_scroll.size.y) / 3.0)
	big_scroll.scroll_horizontal = int(clampf(big_scroll.scroll_horizontal, tl.x + cs + pad - big_scroll.size.x, tl.x - pad))
	big_scroll.scroll_vertical = int(clampf(big_scroll.scroll_vertical, tl.y + cs + pad - big_scroll.size.y, tl.y - pad))
	big_am.queue_redraw()


## The right stick scrolls the big map (called every frame).
func _pad_pan_big_map(delta: float) -> void:
	if not pad_mode or big_scroll == null or not is_instance_valid(big_scroll):
		return
	var v := Vector2(Input.get_joy_axis(_pad_dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(_pad_dev, JOY_AXIS_RIGHT_Y))
	if v.length() < 0.25:
		return
	big_scroll.scroll_horizontal += int(v.x * 900.0 * delta)
	big_scroll.scroll_vertical += int(v.y * 900.0 * delta)
	big_am.queue_redraw()   # the crosshair's box stays inside the view


var _mini_held := false


## Right stick left/right zooms the minimap out/in: one step each time the stick is pushed (called every frame).
func _pad_mini_zoom() -> void:
	var v := Vector2(Input.get_joy_axis(_pad_dev, JOY_AXIS_RIGHT_X), Input.get_joy_axis(_pad_dev, JOY_AXIS_RIGHT_Y))
	if absf(v.x) < 0.35:
		_mini_held = false
		return
	if _mini_held or absf(v.x) < 0.6 or absf(v.x) < absf(v.y) * 1.5:
		return
	_mini_held = true
	if not pad_mode or immersive or not Pad.active or wheel != null or _overlay() != null \
			or (big_map != null and is_instance_valid(big_map)):
		return
	if Display.step_minimap(1 if v.x > 0.0 else -1):
		automap.set("view_squares", Display.minimap_view)
		automap.queue_redraw()


func _open_big_map() -> void:
	if big_map != null and is_instance_valid(big_map):
		big_map.queue_free()
	# A movable window a little larger than the minimap, which replaces it while it is open.
	var win := UI.window("Automap")
	if pad_mode:
		# Controller: big map in the middle of the picture in the controller's frame; the buttons are LB/RB etc.
		UI.place(win, 0.2, 0.02, 0.8, 1.0 - PAD_STRIP - 0.02)
		_pad_frame(win, true)
		add_child(win)
	else:
		UI.place(win, 0.50, 0.0, 1.0, 0.72)
		add_child(win)
		WinLayout.manage(win, "dungeon", "bigmap")
	big_map = win
	Game.big_map_on = true
	map_win.visible = false
	win.tree_exiting.connect(_big_map_gone.bind(win))
	var body := UI.vbox(6)
	UI.window_body(win).add_child(body)
	var bar := UI.hbox(6)
	body.add_child(bar)
	var levels := []
	for d in range(1, DB.MAX_DEPTH + 1):
		if d == Game.depth or not Game.explored_for(d).is_empty():
			levels.append(d)
	var am: Control = Automap.new()
	am.set("dungeon", self)
	am.set("show_depth", Game.depth)
	am.set("cell", 22.0)
	am.set("pad_style", pad_mode)
	am.set("on_cell", _map_cell_menu)
	big_am = am
	am.mouse_filter = Control.MOUSE_FILTER_PASS
	var lvl_label := UI.label("", 16)
	lvl_label.custom_minimum_size.x = 110
	lvl_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var show := func(d: int) -> void:
		am.set("show_depth", d)
		am.set("plotted_level", -1)
		am.queue_redraw()
		lvl_label.text = "Level %d" % d
		UI.set_window_title(win, "Automap (Level %d)" % d)
	var step := func(delta: int) -> void:
		var i := levels.find(int(am.get("show_depth")))
		i = clampi(i + delta, 0, levels.size() - 1)
		show.call(int(levels[i]))
	bar.add_child(UI.button(" ▲ ", func(): step.call(-1)))
	bar.add_child(lvl_label)
	bar.add_child(UI.button(" ▼ ", func(): step.call(1)))
	bar.add_child(UI.button("Current", func(): show.call(Game.depth)))
	bar.add_child(UI.label("   Zoom", 14))
	for z in [[" − ", 0.8], [" + ", 1.25]]:
		var f: float = z[1]
		bar.add_child(UI.button(z[0], func():
			am.set("cell", clampf(float(am.get("cell")) * f, 8.0, 48.0))
			am.custom_minimum_size = Vector2.ZERO
			am.queue_redraw()))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	# Redraw the map (like right-click), also for touch screens without right-click.
	bar.add_child(UI.button("Redraw", func():
		am.call("replot")
		if automap != null:
			automap.call("replot")))
	bar.add_child(UI.access(UI.button("Close", _close_big_map, 100), "c"))
	var scroll := ScrollContainer.new()
	big_scroll = scroll
	body.add_child(UI.expand(scroll))
	_bm_step = step
	_bm_show = show
	_bm_zoom = func(f: float) -> void:
		am.set("cell", clampf(float(am.get("cell")) * f, 8.0, 48.0))
		am.custom_minimum_size = Vector2.ZERO
		am.queue_redraw()
	if pad_mode:
		bar.visible = false
		scroll.get_v_scroll_bar().self_modulate = Color(1, 1, 1, 0)
		scroll.get_h_scroll_bar().self_modulate = Color(1, 1, 1, 0)
		var pc := PadHud.chip()
		pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(pc)
		var pr := UI.hbox(16)
		pc.add_child(pr)
		for e in [["LB RB", "Level"], ["LT RT", "Zoom"], ["LS", "Crosshair"], ["RS", "Move map"], ["Y", "Current"], ["B", "Close"]]:
			var row := UI.hbox(5)
			for k in String(e[0]).split(" "):
				row.add_child(PadHud.glyph(k, 13))
			var l := UI.label(String(e[1]), 15, PadHud.TEXT)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(l)
			pr.add_child(row)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.13, 0.08, 0.05) if pad_mode else Color(0.5, 0.5, 0.5)
	scroll.add_theme_stylebox_override("panel", bg)
	scroll.add_child(am)
	show.call(Game.depth)
	_pad_update_prompts()
	# Scroll to where you stand.
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll):
		_center_big_map()


# --- Map menu: walk here, notes and the Seer's marker --------------------------------------

## Left-click on a square on the big map.
func _map_cell_menu(d: int, cell: Vector2i, at: Vector2) -> void:
	var pm := PopupMenu.new()
	var T := func(en: String, da: String) -> String: return Automap._tr(en, da)
	var here := d == Game.depth
	var path: Array = find_path(Game.pos, cell) if here else []
	var walk_ok := here and not in_combat and path.size() > 1
	pm.add_item(T.call("Walk here", "Gå hertil"), 0)
	pm.set_item_disabled(0, not walk_ok)
	if here and not walk_ok and cell != Game.pos:
		pm.set_item_tooltip(0, T.call("No known safe way there.", "Ingen kendt, sikker vej derhen."))
	var note := Game.map_note(d, cell)
	pm.add_item(T.call("Edit note…", "Ret note…") if note != "" else T.call("Add note…", "Skriv en note…"), 1)
	if note != "":
		pm.add_item(T.call("Remove note", "Fjern noten"), 2)
	if Game.seer_mark_on(d) == cell:
		pm.add_item(T.call("Remove the Seer's mark", "Fjern Seerens markør"), 3)
	pm.id_pressed.connect(_map_menu_pick.bind(d, cell, path))
	pm.popup_hide.connect(pm.queue_free)
	add_child(pm)
	pm.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


func _map_menu_pick(id: int, d: int, cell: Vector2i, path: Array) -> void:
	match id:
		0:
			_walk_start(path)
		1:
			_ask_note(d, cell)
		2:
			Game.set_map_note(d, cell, "")
			_redraw_maps()
		3:
			Game.clear_seer_mark()
			_redraw_maps()


func _ask_note(d: int, cell: Vector2i) -> void:
	var dlg := AcceptDialog.new()
	dlg.title = Automap._tr("Note on the map", "Note på kortet")
	var vb := VBoxContainer.new()
	vb.add_child(UI.label(Automap._tr("Note for this square (empty = remove):", "Note til feltet (tom = fjern):"), 15))
	var ed := LineEdit.new()
	ed.max_length = 80
	ed.custom_minimum_size.x = 320
	ed.text = Game.map_note(d, cell)
	vb.add_child(ed)
	dlg.add_child(vb)
	dlg.add_cancel_button("Cancel")
	add_child(dlg)
	var save := func():
		Game.set_map_note(d, cell, ed.text)
		dlg.queue_free()
		_redraw_maps()
	dlg.confirmed.connect(save)
	ed.text_submitted.connect(func(_t): dlg.hide(); save.call())
	dlg.canceled.connect(dlg.queue_free)
	UI.popup_dialog(dlg)
	ed.grab_focus()


## Squares "Walk here" avoids (unless it is the target): traps and squares that move you.
const WALK_AVOID := Levels.PIT | Levels.CHUTE | Levels.TELEPORT | Levels.SPINNER | Levels.WATER \
	| Levels.QUICKSAND | Levels.EXTINGUISH | Levels.FACE_N | Levels.FACE_E | Levels.FACE_S | Levels.FACE_W


## Shortest path over squares the party knows (explored squares, known doors). [] = no path.
func find_path(from: Vector2i, to: Vector2i) -> Array:
	var ex := Game.explored_for(Game.depth)
	if from == to or not ex.has(Levels.key(to)):
		return []
	var prev := {from: from}
	var queue := [from]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if p == to:
			break
		for dir in 4:
			var q: Vector2i = p + Game.DIRS[dir]
			if prev.has(q) or not ex.has(Levels.key(q)):
				continue
			var e := Levels.edge(level, p, dir)
			if e == Levels.Edge.WALL or (e == Levels.Edge.SECRET and not Game.knows_secret(Game.depth, p, dir)):
				continue
			var known := Levels.flags(level, q) & (Game.MAP_FEATURES | Game.noted_features(Game.depth, q))
			if q != to and (known & WALK_AVOID):
				continue
			prev[q] = p
			queue.append(q)
	if not prev.has(to):
		return []
	var path := [to]
	while path[0] != from:
		path.push_front(prev[path[0]])
	return path


## The path "Walk here" is following (the first square is where you stand).
var walk_path: Array = []
var _walk_wait := 0.0


func _walk_start(path: Array) -> void:
	if path.size() < 2:
		return
	if Game.is_lost(Game.lost_leader()):
		msg(Automap._tr("You are lost and cannot find the way.", "I er faret vild og kan ikke finde vejen."))
		return
	walk_path = path.duplicate()
	_walk_wait = 0.0


func _walk_stop(why: String) -> void:
	walk_path = []
	if why != "":
		msg(why)


## One step at a time: turn toward the next square, walk, and stop at combat, or if the party ends up
## somewhere other than expected (for example a trap).
func _walk_tick() -> void:
	if walk_path.is_empty() or moving:
		return
	if in_combat:
		_walk_stop(Automap._tr("Stopped: monsters!", "Stoppet: monstre!"))
		return
	if Game.pos != walk_path[0]:
		_walk_stop(Automap._tr("Stopped: you are not where you expected.", "Stoppet: I er ikke der, I ventede."))
		return
	if walk_path.size() < 2:
		walk_path = []
		return
	# Wait for open dialogs (for example chests or questions).
	for ch in get_children():
		if ch is Window and (ch as Window).visible and (ch as Window).exclusive:
			return
	var nxt: Vector2i = walk_path[1]
	var dir: int = Game.DIRS.find(nxt - Game.pos)
	if dir < 0:
		_walk_stop("")
		return
	if dir != Game.facing:
		_turn(1 if dir == (Game.facing + 1) % 4 else -1)
		return
	walk_path.pop_front()
	_step(0)
	if Game.pos != nxt:
		_walk_stop(Automap._tr("Stopped: the way is blocked.", "Stoppet: vejen er spærret."))


func _is_floor(p: Vector2i) -> bool:
	return Levels.is_floor(level, p)


func _cell_center(p: Vector2i) -> Vector3:
	return Vector3((p.x + 0.5) * CELL, EYE, (p.y + 0.5) * CELL)


## Phone/tablet: a movable window with big arrows and the most important combat buttons, so they
## can be reached with the thumb on the right side.
##   Side ◀   Forward   Side ▶
##   Turn L   Fight  Turn R
##   Spell   Back  Open
func _build_touch_pad() -> void:
	var w := UI.window("Controls")
	UI.place(w, 0.75, 0.70, 1.0, 1.0)
	WinLayout.manage(w, "dungeon", "touch")
	desk.add_child(w)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 4)
	UI.window_body(w).add_child(g)
	var cells: Array[Control] = [
		_touch_text("Side", _step.bind(3), 3),
		_arrow_button(0, _step.bind(0), Lang.t("Frem")),
		_touch_text("Side", _step.bind(1), 1),
		_arrow_button(3, _turn.bind(-1), Lang.t("Drej V")),
		_touch_text("Fight", _fight_button),
		_arrow_button(1, _turn.bind(1), Lang.t("Drej H")),
		_touch_text("Spell", _spell_button),
		_arrow_button(2, _step.bind(2), Lang.t("Tilbage")),
		_touch_text("Open", _open_key),
	]
	for c in cells:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size = Vector2(56, 44)
		g.add_child(c)
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL


## Text button for the touch window; with `side` (1 right, 3 left) it gets a small arrow below the text.
func _touch_text(text: String, cb: Callable, side: int = -1) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(cb)
	if side >= 0:
		b.text = "Step"
		b.draw.connect(func():
			var c := Vector2(b.size.x / 2.0, b.size.y * 0.84)
			var r := minf(b.size.x, b.size.y) * 0.13
			var f := Vector2(1, 0) if side == 1 else Vector2(-1, 0)
			var col := Color(0.08, 0.08, 0.3)
			b.draw_colored_polygon(PackedVector2Array([c + f * r * 1.5, c + Vector2(0, r), c - Vector2(0, r)]), col)
			b.draw_rect(Rect2(Vector2(minf(c.x, c.x - f.x * r * 1.3), c.y - r * 0.35), Vector2(r * 1.3, r * 0.7)), col))
	return b


## Button with a drawn arrow (0 up, 1 right, 2 down, 3 left), like the original's arrow buttons.
func _arrow_button(dir: int, cb: Callable, tip: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(44, 30)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.pressed.connect(cb)
	var ip := "res://own_art/ui/icons/%s.png" % ["arrow_up", "turn_right", "arrow_down", "turn_left"][dir]
	if UI.skinned and ResourceLoader.exists(ip):
		b.icon = load(ip)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 26)
		return b
	b.draw.connect(func(): _draw_arrow(b, dir))
	return b


func _draw_arrow(b: Button, dir: int) -> void:
	var c := b.size / 2.0
	var r := minf(b.size.x, b.size.y) * 0.32
	var fwd: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][dir]
	var side := Vector2(-fwd.y, fwd.x)
	var col := Color(0.08, 0.08, 0.3)
	var head := PackedVector2Array([c + fwd * r, c + side * r * 0.85, c - side * r * 0.85])
	b.draw_colored_polygon(head, col)
	var shaft := PackedVector2Array([c + side * r * 0.32, c - side * r * 0.32,
		c - side * r * 0.32 - fwd * r, c + side * r * 0.32 - fwd * r])
	b.draw_colored_polygon(shaft, col)


func _turn(dir: int) -> void:
	if moving:
		return
	Game.facing = (Game.facing + dir + 4) % 4
	yaw -= dir * PI / 2.0
	moving = true
	var tw := create_tween()
	tw.tween_property(rig, "rotation:y", yaw, MOVE_TIME)
	tw.tween_callback(_after_turn)


func _after_turn() -> void:
	moving = false
	_reveal()
	_update_labels()


func _step(offset: int) -> void:
	if in_combat:
		# Within the same room the monsters follow along, and the fight goes on (CombatTick).
		var dir0 := (Game.facing + offset) % 4
		var to0: Vector2i = Game.pos + Game.DIRS[dir0]
		var a0 := Levels.area(level, Game.pos) if not level["areas"].is_empty() else -1
		if not moving and a0 > 0 and Levels.can_move(level, Game.pos, dir0) and Levels.area(level, to0) == a0 \
				and not Game.is_paralyzed(Game.active_char()):
			var from0 := Game.pos
			Game.pos = to0
			# The fight's chest belongs to the room and follows the party around in it.
			_move_combat_chest(from0, to0)
			moving = true
			var tw0 := create_tween()
			tw0.tween_property(rig, "position", _cell_center(to0), MOVE_TIME)
			# A step during combat is a step like any other (the original's StepForward does not
			# tell them apart): the square takes effect (pit, teleport square, chute, Extinguish, fog, anti-magic,
			# rotator), and the turn counts. Before, all of that was skipped.
			tw0.tween_callback(_after_step)
			return
		_flee_step(offset)
		return
	if moving:
		return
	var dir := (Game.facing + offset) % 4
	var d: Vector2i = Game.DIRS[dir]
	var target := Game.pos + d
	if not Levels.can_move(level, Game.pos, dir):
		Sound.play("OUCH")
		msg(Lang.t("[color=#606060]Der er en mur.[/color]"))
		Game.learn_edge(Game.depth, Game.pos, dir)
		_redraw_maps()
		return
	if Levels.edge(level, Game.pos, dir) == Levels.Edge.SECRET \
			and not Game.knows_secret(Game.depth, Game.pos, dir):
		Game.find_secret(Game.depth, Game.pos, dir)
		msg(Lang.t("[color=#806000]I finder en hemmelig dør![/color]"))
		Sound.play("FOUND")
	Game.pos = target
	moving = true
	var tw := create_tween()
	tw.tween_property(rig, "position", _cell_center(target), MOVE_TIME)
	tw.tween_callback(_after_step)


## As in the original you flee by walking away. The monsters can block the way,
## and then you have to keep trying.
func _flee_step(offset: int) -> void:
	if moving:
		return
	var dir := (Game.facing + offset) % 4
	if not Levels.can_move(level, Game.pos, dir):
		Sound.play("OUCH")
		msg(Lang.t("[color=#606060]Der er en mur.[/color]"))
		Game.learn_edge(Game.depth, Game.pos, dir)
		return
	if combat.call("try_flee"):
		_step(offset)


func _after_step() -> void:
	moving = false
	# Lost? Three chances per step to figure it out; known ground decides it.
	var known := Game.explored_for(Game.depth).has("%d,%d" % [Game.pos.x, Game.pos.y])
	if Game.is_lost(Game.lost_leader(), true) or known:
		for t in Game.work_out_where(known):
			msg(t)
	_reveal()
	_update_labels()
	_arrive()


## The party stands on a new square: after a step (also during combat), a teleport square or a
## teleport trap. The square takes effect, the turn counts, and the room's monsters are met. hops counts
## teleport squares in a chain (the original has no limit; here the chain stops after eight).
func _arrive(hops: int = 0) -> void:
	var p := Game.pos
	if not in_combat and p == level["boss"] and not Game.boss_dead and Display.boss:
		_start_combat(Game.boss_encounter(), true)
		return
	if _special_square(p, hops):
		return
	steps_since_fight += 1
	Game.turn += 1
	if Game.turn % 300 == 0:
		Game.day += 1
	# Old, unopened chests disappear (the room is refilled): also in the 3D picture.
	Game.prune_chests()
	for key in chest_nodes.keys():
		var xy := String(key).split(",")
		if Game.chest_at(Game.depth, Vector2i(int(xy[0]), int(xy[1]))).is_empty():
			(chest_nodes[key] as Node).queue_free()
			chest_nodes.erase(key)
	if Game.party_dead():
		_wiped()
		return
	_left_behind()
	_refresh_party()
	if in_combat:
		# The fight goes on in the same room (the chest is shown in the combat window).
		return
	_show_chest()
	# Stairs squares belong to the room like all other squares (the original does not ask about stairs).
	if not level["areas"].is_empty():
		_check_room(p)
		return
	if level["up"].has(p) or level["down"].has(p):
		return
	var chance := minf(0.06 + 0.006 * Game.depth, 0.14)
	if steps_since_fight > 3 and Game.rng.randf() < chance:
		_start_combat(Game.encounter(Game.depth), false)


## As in the original only the square you stand on goes on the map. Perception can
## discover traps and special squares right ahead. In fog you only know the walls
## you walk into.
func _reveal() -> void:
	var p := Game.pos
	var fog := (Levels.flags(level, p) & Levels.FOG) != 0
	if fog:
		# MapRecord.OnEntry: in fog no edges are written, only the walls you walk into.
		Game.mark_fog(Game.depth, p)
	else:
		_mark(p)
	# The Seer's marker disappears when the party gets there.
	if Game.seer_mark_on(Game.depth) == p:
		Game.clear_seer_mark()
		msg("[color=#006000]%s[/color]" % Automap._tr("You have reached the place the Seer told you about.",
			"I er nået til det sted, Seeren fortalte om."))
	_perceive_ahead()
	_perceive_secrets()


## mdrmazPerceiveAhead (PerceiveAhead.cs, MAZEMOD.BAS:466-600): after every step and every
## turn you look into the square ahead, if there is no wall, door or secret door in between.
## Each of the eight things is rolled separately against the party's best perception (at most 95). It does not ask
## whether you knew it already, so a pit right ahead can be reported again, as in the original.
const DETECT := [[Levels.QUICKSAND, "Quicksand", "Quicksand"], [Levels.STAIRS_UP, "Stairs Up", "Stairs Up"],
	[Levels.STAIRS_DOWN, "Stairs Down", "Stairs Down"], [Levels.TELEPORT, "a Teleporter", "a Teleporter"],
	[Levels.CHUTE, "a Chute", "a Chute"], [Levels.PIT, "a Pit", "a Pit"],
	[Levels.SPINNER, "a rotator", "a Rotator"], [Levels.EXTINGUISH, "an Extinguish square", "an Extinguish Square"]]


func _perceive_ahead() -> void:
	if Levels.edge(level, Game.pos, Game.facing) != Levels.Edge.OPEN:
		return
	var q: Vector2i = Game.pos + Game.DIRS[Game.facing]
	if not Levels._inside(level, q):
		return
	var v := Levels.flags(level, q)
	var c := Game.best_perceiver()
	if c.is_empty():
		return
	var best := minf(float(Game.perception_chance(c)), 95.0)
	var in_qs := (Levels.flags(level, Game.pos) & Levels.QUICKSAND) != 0
	var found := false
	for d in DETECT:
		if not (v & int(d[0])):
			continue
		if not (Game.rng.randf() * 100.0 < best):
			continue
		Game.note_feature(Game.depth, q, int(d[0]))
		found = true
		if int(d[0]) == Levels.QUICKSAND and in_qs:
			continue
		if Game.party.size() > 1:
			msg("[color=#000080]\"%s\" detects %s ahead of the party.[/color]" % [c["name"], d[2]])
		else:
			msg("[color=#000080]You detect %s ahead of you.[/color]" % d[1])
	if found:
		_redraw_maps()
		_update_surfaces()


## Perception can discover secret doors in the squares around you. One roll is made
## per wall every time you enter the square (turning around gives no more tries).
var _secret_square := ""
var _secret_rolls := {}


func _perceive_secrets() -> void:
	var here := "%d:%d,%d" % [Game.depth, Game.pos.x, Game.pos.y]
	if here != _secret_square:
		_secret_square = here
		_secret_rolls = {}
	for d in 4:
		if Levels.edge(level, Game.pos, d) != Levels.Edge.SECRET:
			continue
		if Game.knows_secret(Game.depth, Game.pos, d) or _secret_rolls.has(d):
			continue
		_secret_rolls[d] = true
		var c := Game.best_perceiver()
		# The original: one roll each time you step next to it: Int(Rnd × 100) < perception / 5.
		if c.is_empty() or int(Game.rng.randf() * 100) >= Game.perception_chance(c) / 5.0:
			continue
		Game.find_secret(Game.depth, Game.pos, d)
		var where: String = ["north", "east", "south", "west"][d]
		if Game.party.size() > 1:
			msg("[color=#806000]\"%s\" detects a secret door to the %s.[/color]" % [c["name"], where])
		else:
			msg("[color=#806000]You detect a secret door to the %s.[/color]" % where)
		Sound.play("FOUND")
		_redraw_maps()


func _mark(p: Vector2i) -> void:
	if Levels.is_floor(level, p):
		Game.mark_explored(Game.depth, p)


## Mordor maps: the monsters live in the rooms. Each room has its own crew,
## and lairs always have the same kind of monster. Corridors (room 0) only have wanderers.
func _check_room(p: Vector2i) -> void:
	var a := Levels.area(level, p)
	if a == current_area:
		# The original has no wandering monsters in the corridors (room 0).
		return
	current_area = a
	if a == 0:
		return
	var lair := int(level["lairs"].get(str(a), 0))
	# Stud squares: tougher monsters, often from the level below.
	var stud := (Levels.flags(level, p) & Levels.STUD) != 0
	var mask := int(level.get("masks", {}).get(str(a), -1))
	var groups := Game.room_monsters(Game.depth, a, lair, Game.depth + 1 if stud else -1, mask, stud)
	if groups.is_empty():
		return
	var mons := Game.monsters_from_groups(groups)
	if mons.is_empty():
		return
	var rk := Game.room_key(Game.depth, a)
	mons[0]["engaged"] = bool(Game.rooms.get(rk, {}).get("engaged", true))
	room_key = Game.room_key(Game.depth, a)
	if lair > 0:
		msg(Lang.t("[color=#b05000]I træder ind i en monsterhule![/color]"))
	_start_combat(mons, false)


## Teleporters, chutes and rotators from Mordor's maps.
func _special_square(p: Vector2i, hops: int = 0) -> bool:
	var v := Levels.flags(level, p)
	var k := Levels.key(p)
	if v & Levels.TELEPORT and not level["tele"].has(k):
		# Without a record in the map's teleport table nothing happens except the sound and perception
		# (MAZEMOD.BAS:1789-1791).
		Sound.play("TELEPORT")
		_perc(14)
	elif level["tele"].has(k):
		if v & Levels.TELEPORT:
			_perc(14)
		var t: Array = level["tele"][k]
		var dest_depth := int(t[2])
		var dest := Vector2i(int(t[0]), int(t[1]))
		if dest_depth > 0 and dest_depth != Game.depth and dest_depth <= DB.MAX_DEPTH:
			# During combat: the party leaves the room, and the monsters stay.
			_leave_fight()
			Game.depth = dest_depth
			var other := Levels.get_level(dest_depth, DB.MAPS, Game.level_seed(dest_depth), DB.MAX_DEPTH)
			Game.pos = dest if Levels.is_floor(other, dest) else Levels.random_floor(other, Game.rng)
			_lost_if_unmapped(dest_depth, Game.pos)
			Sound.play("TELEPORT")
			Game.goto("dungeon", {"keep_log": true, "enter_room": true, "msg": Lang.t("[color=#6000a0]Et teleportfelt river jer med til niveau %d![/color]") % dest_depth})
			return true
		if not Levels.is_floor(level, dest):
			dest = Levels.random_floor(level, Game.rng)
		# During combat: if the party lands in the same room, the fight goes on (and the chest follows);
		# otherwise the party leaves the room, and the monsters stay.
		if in_combat:
			if not level["areas"].is_empty() and Levels.area(level, dest) == Levels.area(level, p):
				_move_combat_chest(p, dest)
			else:
				_leave_fight()
		Game.pos = dest
		_lost_if_unmapped(Game.depth, dest)
		rig.position = _cell_center(dest)
		Sound.play("TELEPORT")
		msg(Lang.t("[color=#6000a0]Luften flimrer – et teleportfelt flytter jer![/color]"))
		_reveal()
		_update_labels()
		# The square the party lands on takes effect in turn, and afterwards the room's monsters are met: the whole
		# square routine is run again on the new square, and then mdrmazShowMaze (MAZEMOD.BAS:1891-1896,
		# OpenDejenol TeleporterSquare: RerunSquare + SettleArea). Before, neither happened.
		if hops < 8:
			_arrive(hops + 1)
		return true
	if v & Levels.CHUTE and Game.depth < DB.MAX_DEPTH:
		# Chute (MAZEMOD.BAS:1839-1876, Chute.cs): one at a time, the leader first. Those levitating can
		# stay up; if the leader falls in a party, it asks whether the rest should follow.
		var falls := []
		for cm in Game.party:
			falls.append(cm["alive"] and not Game.chute_floats(cm))
		# If the leader falls during combat, the party leaves the room: the fight ends, and the monsters stay.
		if bool(falls[0]):
			_leave_fight()
		if bool(falls[0]) and Game.party.size() > 1:
			var d := ConfirmationDialog.new()
			d.title = "Follow Leader?"
			d.dialog_text = "Your party leader has fallen down a chute.  Do you wish the party to follow them?"
			d.ok_button_text = "Yes"
			d.cancel_button_text = "No"
			d.confirmed.connect(func():
				d.queue_free()
				var all := []
				for cm in Game.party:
					all.append(bool(cm["alive"]))
				_chute(all, false))
			d.canceled.connect(func():
				d.queue_free()
				_chute(falls, false))
			add_child(d)
			UI.popup_dialog(d)
			return true
		if falls.has(true):
			_chute(falls, false)
			return true
		if Game.party[Game.active]["alive"]:
			msg("There is a chute here.  Select TAKE to use.")
	_terrain(v)
	if Game.party_dead():
		_wiped()
		return true
	if v & Levels.SPINNER:
		var lostmsg := Game.lose_direction()
		if lostmsg != "":
			msg(lostmsg)
		Game.facing = Game.rng.randi_range(0, 3)
		yaw = -Game.facing * PI / 2.0
		rig.rotation.y = yaw
		msg(Lang.t("[color=#6000a0]Rummet snurrer rundt om jer – hvilken vej er nord?[/color]"))
		_update_labels()
		if automap != null:
			automap.queue_redraw()
		if big_am != null and is_instance_valid(big_am):
			big_am.queue_redraw()
	return false


## Those who fall down (fall[i] for party member i). taken: TAKE, no sound.
## Whoever does not end up in the same place as the leader leaves the party (sub0908).
func _chute(fall: Array, taken: bool) -> void:
	var k := Levels.key(Game.pos)
	var target := mini(DB.MAX_DEPTH, Game.depth + int(level["chutes"].get(k, 1)))
	var below := Levels.get_level(target, DB.MAPS, Game.level_seed(target), DB.MAX_DEPTH)
	var land := Game.pos if Levels.is_floor(below, Game.pos) else Levels.random_floor(below, Game.rng)
	var lines := []
	var members := Game.party.duplicate()
	var leader_falls := bool(fall[0])
	for i in members.size():
		var cm: Dictionary = members[i]
		if not bool(fall[i]):
			continue
		var cd := Game.chute_damage(cm, target)
		if cd > 0:
			cm["hp"] = maxi(0, int(cm["hp"]) - cd)
			if cm == Game.active_char():
				lines.append("You have fallen into a chute for %d hits." % cd)
			elif leader_falls:
				lines.append("\"%s\" has fallen into a chute for %d hits." % [cm["name"], cd])
			if int(cm["hp"]) <= 0:
				cm["alive"] = false
				cm["killed_by"] = "a fall down a chute"
	if not taken:
		Sound.play("FALL")
	# Those who end up somewhere other than the leader disappear from the party. If the fight goes on (the leader
	# levitates), those left keep their orders, even though the party's numbers shift.
	var orders_before: Array = combat.call("orders_snapshot") if in_combat else []
	for i in range(members.size() - 1, 0, -1):
		if bool(fall[i]) == leader_falls:
			continue
		var cm: Dictionary = members[i]
		lines.append("\"%s\" has disappeared from view!" % cm["name"])
		Game.leave(Game.party.find(cm))
		if bool(fall[i]):
			cm["loc"] = [target, land.x, land.y, Game.facing]
	if in_combat:
		combat.call("orders_restore", orders_before)
	Game.save_game()
	if not leader_falls:
		for l in lines:
			msg(l)
		_refresh_party()
		return
	if Game.party_dead():
		Game.depth = target
		Game.pos = land
		_wiped()
		return
	Game.depth = target
	Game.pos = land
	_lost_if_unmapped(target, Game.pos)
	# Whoever died in the fall is laid down where the party lands, at once. Before, the body was only
	# laid down at the next step, one square from where they fell.
	var fallen := Game.drop_dead()
	var dead_line := ""
	if not fallen.is_empty():
		dead_line = "\n" + Lang.t("[color=#c00000]%s er død. Liget ligger her.[/color]" if pad_mode
			else "[color=#c00000]%s er død. Liget ligger her (P = saml op).[/color]") % ", ".join(fallen)
	Game.goto("dungeon", {"keep_log": true, "enter_room": true, "msg": Lang.t("[color=#b05000]I falder ned til niveau %d.[/color]") % target
		+ (" " + Game.join_msgs(lines) if not lines.is_empty() else "") + dead_line})


func _perc(bit: int) -> void:
	var line := Game.perceive_square(bit)
	if line != "":
		msg("[color=#000080]%s[/color]" % line)
		_redraw_maps()
		_update_surfaces()


## Was the party in anti-magic on the previous square? (Only for the message in _terrain.)
var _was_anti := false


## The original's other squares: Face squares, pit, water, quicksand, anti-magic,
## extinguish and fog. Levitation (Feather Essence) protects against most of them.
func _terrain(v: int) -> void:
	# Perception on the square you stand on: only the square types you cannot see (Perception.Noticeable).
	for bit in [6, 7, 8, 9, 10, 17, 18, 22]:
		if v & (1 << bit):
			_perc(bit)
	# Game.anti_magic and Game.in_fog are now read directly from the map; here only whether the party
	# was already in anti-magic is remembered, so the message comes once when you step in.
	var now_anti := (v & (Levels.ANTI_MAGIC | Levels.EXTINGUISH)) != 0
	# The message only if the square is discovered; otherwise you only discover it when a spell is refused.
	if now_anti and not _was_anti and Game.noted_features(Game.depth, Game.pos) & (Levels.ANTI_MAGIC | Levels.EXTINGUISH):
		msg("[color=#6000a0]Anti-Magic area![/color]")
	_was_anti = now_anti
	# Stepping out into water or quicksand is just a sound (MAZEMOD.BAS:1703-1707).
	if v & (Levels.WATER | Levels.QUICKSAND) and not Game.has_state(Game.active_char(), "levitate"):
		Sound.play("WADE")
	if v & Levels.EXTINGUISH:
		Sound.play("EXTING")
		for c in Game.alive_members():
			Game.clear_spell_effects(c)
		msg(Lang.t("[color=#6000a0]Et slukkefelt fjerner al magi fra jer.[/color]"))
	var faces := [Levels.FACE_N, Levels.FACE_E, Levels.FACE_S, Levels.FACE_W]
	for d in 4:
		if v & int(faces[d]):
			Game.facing = d
			yaw = -Game.facing * PI / 2.0
			rig.rotation.y = yaw
			_update_labels()
	_set_fog(v & Levels.FOG != 0)
	_set_floor_overlay(v)
	for c in Game.alive_members():
		# Pit (MAZEMOD.BAS:1750-1757). Water and quicksand work on the ailment clock.
		if v & Levels.PIT:
			var dmg := Game.pit_damage(c)
			if dmg <= 0:
				msg(Lang.t("%s svæver over en grube.") % c["name"])
			else:
				c["hp"] = int(c["hp"]) - dmg
				Sound.play("FALL")
				msg("[color=#b00000]%s has fallen into a pit for %d hits.[/color]" % [c["name"], dmg])
		if int(c["hp"]) <= 0:
			c["hp"] = 0
			c["alive"] = false
			c["killed_by"] = "the dungeon"
	_left_behind()
	_refresh_party()


var env: Environment


var fog_rect: TextureRect


var floor_rect: TextureRect
var _floor_kind := ""
var fog_wisps: ColorRect
## Water and quicksand in 3D: one surface per known square (key "x,y").
var _surfaces := {}
var _water_mat: ShaderMaterial
## Fog squares seen from outside (key "x,y"), so you can see the fog before you walk into it.
var _fog_cells := {}
var _sand_mat: ShaderMaterial


## HD Graphics turned on = our own 3D style; otherwise the original's flat pictures.
func _fx3d() -> bool:
	return Display.hd


## The fog in 3D: soft cloud puffs (billboards) in all fog squares, so you can see the fog
## before you walk into it. The puffs in the square you stand in are hidden (the screen fog covers that).
func _update_fog_cells() -> void:
	if world == null:
		return
	if not _fx3d():
		for k in _fog_cells:
			(_fog_cells[k] as Node).queue_free()
		_fog_cells.clear()
		return
	if _fog_cells.is_empty():
		_build_fog_puffs()
	var mi := _fog_cells.get("mesh") as MultiMeshInstance3D
	if mi != null:
		(mi.material_override as ShaderMaterial).set_shader_parameter("hide_cell", Vector2(Game.pos))


func _build_fog_puffs() -> void:
	var cells := []
	for y in int(level["h"]):
		for x in int(level["w"]):
			var p := Vector2i(x, y)
			if Levels.is_floor(level, p) and (Levels.flags(level, p) & Levels.FOG):
				cells.append(p)
	if cells.is_empty():
		var none := Node3D.new()
		world.add_child(none)
		_fog_cells["none"] = none
		return
	var per := 16
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	mm.mesh = qm
	mm.instance_count = cells.size() * per
	# Fixed randomness per level, so the fog looks the same every time.
	var r := RandomNumberGenerator.new()
	r.seed = hash(Game.depth * 7919)
	var i := 0
	for p in cells:
		# Sides with wall/door (1 north, 2 east, 4 south, 8 west): the fog must not poke through there.
		var wmask := 0
		for dd in 4:
			if Levels.edge(level, p, dd) != Levels.Edge.OPEN:
				wmask |= 1 << dd
		for k in per:
			var size := r.randf_range(1.5, 2.2)
			var pos := Vector3((p.x + 0.5) * CELL + r.randf_range(-0.75, 0.75),
				r.randf_range(0.35, 1.85), (p.y + 0.5) * CELL + r.randf_range(-0.75, 0.75))
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * size), pos))
			mm.set_instance_custom_data(i, Color(r.randf(), wmask / 16.0, 0, 0))
			i += 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fog_cell.gdshader")
	mat.set_shader_parameter("cell", CELL)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The puffs do not move, but billboards can reach outside the box: always draw.
	mi.custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(int(level["w"]) * CELL + 20, 30, int(level["h"]) * CELL + 20))
	world.add_child(mi)
	_fog_cells["mesh"] = mi


var _shore_mats := {}
## Purple, blinking dust in anti-magic squares (key "x,y").
var _sparkles := {}
var _sparkle_mat: StandardMaterial3D


## Anti-magic: purple dust specks that float and blink in the squares the party has been in.
func _update_sparkles() -> void:
	if world == null:
		return
	if not _fx3d():
		for k in _sparkles:
			(_sparkles[k] as Node).queue_free()
		_sparkles.clear()
		return
	# Only anti-magic the party has discovered with perception (it is on the automap), as in the original.
	for fk in Game.explored_for(Game.depth).keys():
		if not String(fk).begins_with("f"):
			continue
		var k := String(fk).substr(1)
		if _sparkles.has(k):
			continue
		var xy := k.split(",")
		if xy.size() != 2:
			continue
		var p := Vector2i(int(xy[0]), int(xy[1]))
		if not Levels.is_floor(level, p) or not (Levels.flags(level, p) & Levels.ANTI_MAGIC):
			continue
		if not (Game.noted_features(Game.depth, p) & Levels.ANTI_MAGIC):
			continue
		_sparkles[k] = _make_sparkles(p)


func _make_sparkles(p: Vector2i) -> CPUParticles3D:
	if _sparkle_mat == null:
		_sparkle_mat = StandardMaterial3D.new()
		_sparkle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_sparkle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sparkle_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_sparkle_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_sparkle_mat.vertex_color_use_as_albedo = true
		_sparkle_mat.albedo_texture = _sparkle_tex()
	var cp := CPUParticles3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	qm.material = _sparkle_mat
	cp.mesh = qm
	cp.amount = 40
	cp.lifetime = 2.6
	cp.preprocess = 2.6
	cp.randomness = 1.0
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	# Kept within the square: the box plus the distance they drift does not reach the walls.
	cp.emission_box_extents = Vector3(CELL * 0.36, WALL_H * 0.38, CELL * 0.36)
	cp.direction = Vector3.UP
	cp.spread = 180.0
	cp.gravity = Vector3(0, 0.03, 0)
	cp.initial_velocity_min = 0.02
	cp.initial_velocity_max = 0.05
	cp.scale_amount_min = 0.5
	cp.scale_amount_max = 1.4
	# Blinks: lights up and goes out a few times during its life.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 1.0])
	g.colors = PackedColorArray([Color(0.8, 0.3, 1.0, 0.0), Color(0.85, 0.45, 1.0, 1.0), Color(0.6, 0.2, 0.9, 0.15),
		Color(0.9, 0.55, 1.0, 1.0), Color(0.6, 0.2, 0.9, 0.1), Color(0.85, 0.4, 1.0, 0.9), Color(0.7, 0.3, 1.0, 0.0)])
	cp.color_ramp = g
	cp.position = Vector3((p.x + 0.5) * CELL, WALL_H * 0.5, (p.y + 0.5) * CELL)
	world.add_child(cp)
	return cp


## A small, round, soft point of light for the dust specks.
func _sparkle_tex() -> Texture2D:
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n / 2.0 + 0.5, y - n / 2.0 + 0.5).length() / (n / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## The water/quicksand material for a square: the sides toward ordinary floor get a wavy shore.
func _shore_mat(p: Vector2i, v: int) -> ShaderMaterial:
	var kind := Levels.WATER if v & Levels.WATER else Levels.QUICKSAND
	var mask := 0
	var dv := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for d in 4:
		var q: Vector2i = p + dv[d]
		if Levels.edge(level, p, d) == Levels.Edge.OPEN and Levels.is_floor(level, q) \
				and not (Levels.flags(level, q) & kind):
			mask |= 1 << d
	var key := "%d:%d" % [kind, mask]
	if not _shore_mats.has(key):
		var base: ShaderMaterial = _water_mat if kind == Levels.WATER else _sand_mat
		var m := base.duplicate() as ShaderMaterial
		m.set_shader_parameter("shore", mask)
		m.set_shader_parameter("cell", CELL)
		_shore_mats[key] = m
	return _shore_mats[key]


## Water and quicksand on the floor in the squares the party has been in (they are on the map too).
func _update_surfaces() -> void:
	_update_fog_cells()
	_update_sparkles()
	if world == null:
		return
	if not _fx3d():
		for k in _surfaces:
			(_surfaces[k] as Node).queue_free()
		_surfaces.clear()
		return
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = load("res://shaders/water.gdshader")
		_sand_mat = ShaderMaterial.new()
		_sand_mat.shader = load("res://shaders/quicksand.gdshader")
	var keys: Array = Game.explored_for(Game.depth).keys()
	keys.append("%d,%d" % [Game.pos.x, Game.pos.y])
	for k in keys:
		# Holes in the floor (pits and chutes) that you have walked on or discovered with perception.
		if String(k).begins_with("f"):
			_add_hole(String(k).substr(1))
			continue
		if String(k).begins_with("s"):
			continue
		_add_hole(String(k))
		if _surfaces.has(k):
			continue
		var xy := String(k).split(",")
		if xy.size() != 2:
			continue
		var p := Vector2i(int(xy[0]), int(xy[1]))
		var v := Levels.flags(level, p)
		if not (v & (Levels.WATER | Levels.QUICKSAND)) or not Levels.is_floor(level, p):
			continue
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(CELL, CELL)
		mi.mesh = pm
		mi.material_override = _shore_mat(p, v)
		mi.position = Vector3((p.x + 0.5) * CELL, 0.03, (p.y + 0.5) * CELL)
		world.add_child(mi)
		_surfaces[k] = mi


## A known hole in the floor on the square "x,y": a pit or a chute. The pit's hole is shown
## when the square is explored (as on the automap) or discovered with perception.
func _add_hole(xy_key: String) -> void:
	var hk := "h" + xy_key
	if _surfaces.has(hk):
		return
	var xy := xy_key.split(",")
	if xy.size() != 2:
		return
	var p := Vector2i(int(xy[0]), int(xy[1]))
	if not Levels.is_floor(level, p):
		return
	var v := Levels.flags(level, p)
	var known := Game.noted_features(Game.depth, p)
	if Game.explored_for(Game.depth).has(xy_key) or p == Game.pos:
		known |= v & (Levels.PIT | Levels.CHUTE)
	var kind := -1
	if v & known & Levels.CHUTE and Game.depth < DB.MAX_DEPTH:
		kind = 1
	elif v & known & Levels.PIT:
		kind = 0
	if kind < 0:
		return
	if _hole_shader == null:
		_hole_shader = load("res://shaders/hole.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _hole_shader
	mat.set_shader_parameter("kind", kind)
	mat.set_shader_parameter("seed", float((p.x * 37 + p.y * 91) % 97))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(CELL * 0.8, CELL * 0.8)
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3((p.x + 0.5) * CELL, 0.035, (p.y + 0.5) * CELL)
	mi.set_meta("hole", kind)
	world.add_child(mi)
	_surfaces[hk] = mi


var _hole_shader: Shader


func _overlay_rect() -> TextureRect:
	var r := TextureRect.new()
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.visible = false
	return r


## A picture of `name` laid `nx` x `ny` times, like the original's tiles.
func _tiled(name: String, nx: int, ny: int) -> Texture2D:
	var img := MordorPics.ui_image(name)
	if img == null:
		return null
	img.convert(Image.FORMAT_RGBA8)
	var out := Image.create(img.get_width() * nx, img.get_height() * ny, false, Image.FORMAT_RGBA8)
	for y in ny:
		for x in nx:
			out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x * img.get_width(), y * img.get_height()))
	return ImageTexture.create_from_image(out)


## Water or quicksand underfoot: the original's strip at the bottom of the picture.
func _set_floor_overlay(v: int) -> void:
	if floor_rect == null:
		return
	_update_surfaces()
	if _fx3d():
		floor_rect.visible = false
		return
	var kind := ""
	if v & Levels.WATER:
		kind = "water"
	elif v & Levels.QUICKSAND:
		kind = "quicksand"
	if kind != _floor_kind:
		_floor_kind = kind
		floor_rect.texture = _tiled(kind, 2, 1) if kind != "" else null
	floor_rect.visible = floor_rect.texture != null
	if floor_rect.visible:
		# The strip is 20 (water) or 18 (quicksand) of the picture's 100 points.
		floor_rect.anchor_top = 1.0 - floor_rect.texture.get_height() / 100.0


func _set_fog(on: bool) -> void:
	if fog_rect != null:
		if on and not _fx3d() and fog_rect.texture == null:
			fog_rect.texture = _tiled("fog", 2, 2)
		fog_rect.visible = on and not _fx3d() and fog_rect.texture != null
	if fog_wisps != null:
		fog_wisps.visible = on and _fx3d()
	if env != null and _fx3d():
		# Light, dense fog: you only see right around you, the rest disappears in the grey.
		var grey := Color(0.62, 0.64, 0.68)
		env.fog_light_color = grey if on else Color.BLACK
		env.background_color = grey if on else Color.BLACK
		env.fog_density = 0.22 if on else 0.07
		return
	if env != null:
		env.fog_light_color = Color.BLACK
		env.background_color = Color.BLACK
	if env == null:
		return
	# In fog you cannot see the maze; you have to feel your way.
	env.fog_density = 2.5 if on else 0.07


# --- Actions ---------------------------------------------------------

## The whole party is dead, no reload. The bodies stay here.
func _mode_text(c: Dictionary) -> String:
	if not in_combat:
		return "None"
	var i := Game.party.find(c)
	return {"fight": "Fight", "defend": "Defend"}.get(String(combat.call("mode_of", i)), "None")


func _wiped() -> void:
	var names := Game.party_wiped()
	Game.goto("gameover", {"names": names})


func _pickup() -> void:
	if in_combat:
		return
	var bodies := Game.bodies_at(Game.depth, Game.pos)
	if bodies.is_empty():
		msg(Lang.t("Der er intet at samle op her."))
		return
	msg(Game.pick_up(String(bodies[0])))
	_refresh_party()
	_update_labels()


## Y with a controller: picks up a body here, otherwise the body the party carries is put down.
func _pad_pickup() -> void:
	if Game.bodies_at(Game.depth, Game.pos).is_empty() and _carrying() != "":
		_drop_body()
	else:
		_pickup()


func _carrying() -> String:
	for c in Game.party:
		if String(c.get("carrying", "")) != "":
			return String(c["carrying"])
	return ""


## Controller: a magically locked chest here, and somebody can cast Charm of Opening. A then casts
## it, since the button for it is not shown in the controller layout.
func _pad_can_unlock() -> bool:
	var ch := Game.chest_at(Game.depth, Game.pos)
	return not ch.is_empty() and bool(ch["locked"]) and not _unlock_caster().is_empty()


## Controller: A is about the chest before stairs and chutes, unless it is locked for good. Then A
## must still take the stairs.
func _pad_chest_first() -> bool:
	if not _chest_here():
		return false
	var p := Game.pos
	var way: bool = level["up"].has(p) or level["down"].has(p) \
		or (Levels.flags(level, p) & Levels.CHUTE and Game.depth < DB.MAX_DEPTH)
	return not way or _pad_can_unlock() or not bool(Game.chest_at(Game.depth, p)["locked"])


func _chest_here() -> bool:
	return not Game.chest_at(Game.depth, Game.pos).is_empty()


func _interact() -> void:
	if moving:
		return
	var p := Game.pos
	var takeable: bool = level["up"].has(p) or level["down"].has(p) \
		or (Levels.flags(level, p) & Levels.CHUTE and Game.depth < DB.MAX_DEPTH)
	if in_combat:
		# Monsters do not block stairs and chutes: you can take them in the middle of combat, and a group
		# that is attacking gets its one round when you leave (MAINMOD2.BAS:3946-4010,
		# MAZEMOD.BAS:816-818; OpenDejenol UseStairs/LeaveArea). The same rule as walking out of the room.
		if not takeable or not combat.call("try_flee"):
			return
		if in_combat or Game.party_dead():
			return
	if level["up"].has(p):
		_go_up()
	elif level["down"].has(p):
		_go_down()
	elif Levels.flags(level, p) & Levels.CHUTE and Game.depth < DB.MAX_DEPTH:
		# TAKE (MAINMOD2.BAS:3996-4009): everyone takes the chute, without roll, question or sound.
		var all := []
		for cm in Game.party:
			all.append(bool(cm["alive"]))
		_chute(all, true)
	elif _chest_here():
		_show_chest()
		msg(Lang.t("Kisten står foran jer."))
	else:
		msg(Lang.t("[color=#606060]Der er intet at gøre her.[/color]"))


func _go_up() -> void:
	if Game.depth <= 1:
		Game.depth = 0
		Game.save_game()
		Game.goto("town", {"msg": Lang.t("Gruppen vender tilbage til byen."), "from_dungeon": true})
		return
	var upper := Levels.get_level(Game.depth - 1, DB.MAPS, Game.level_seed(Game.depth - 1), DB.MAX_DEPTH)
	Game.depth -= 1
	if not (upper["mordor"] and Levels.is_floor(upper, Game.pos)):
		Game.pos = upper["down"][0] if not upper["down"].is_empty() else upper["up"][0]
	Game.goto("dungeon", {"keep_log": true, "enter_room": true, "msg": Lang.t("I går op til niveau %d.") % Game.depth})


func _go_down() -> void:
	if Game.depth >= DB.MAX_DEPTH:
		return
	var lower := Levels.get_level(Game.depth + 1, DB.MAPS, Game.level_seed(Game.depth + 1), DB.MAX_DEPTH)
	Game.depth += 1
	if not (lower["mordor"] and Levels.is_floor(lower, Game.pos)):
		Game.pos = lower["up"][0] if not lower["up"].is_empty() else Levels.random_floor(lower, Game.rng)
	var txt := Lang.t("I stiger ned til niveau %d. Luften bliver koldere.") % Game.depth
	if Game.depth >= DB.MAX_DEPTH and not Game.boss_dead and Display.boss:
		txt += Lang.t(" Et sted hernede venter Dybets Herre...")
	Game.goto("dungeon", {"keep_log": true, "arrive": true, "enter_room": true, "msg": txt})


# --- Chests ---------------------------------------------------------------

## When the chest appears, the party's best right away examines what is wrong
## with it, but the guess can be wrong.
func _fight_button() -> void:
	if in_combat:
		combat.call("toggle_fight")
		_refresh_party()


## The Spell button and the controller's X: a list of everything the party can cast or use.
func _spell_button() -> void:
	var o := _overlay()
	# The Spell button closes the menu again if it is already open.
	if o is CastMenu:
		o.queue_free()
		return
	if o != null:
		return
	CastMenu.open(self, _use_entry)


## Combat choice under X: a new Combat Setting applies at once in a fight that is going on.
func default_mode_changed(i: int) -> void:
	if in_combat:
		combat.call("default_changed", i)
	_refresh_party()


# --- Controller in the dungeon ----------------------------------------------------------
##   D-pad/left stick: up = forward, down = back, left/right = turn
##   LB/RB: sideways          A: Fight in combat / open chest / stairs and action
##   B: Stop in combat / close map   X: Cast/Use menu   Y: Defend in combat / pick up body
##   LT: next monster group (in combat) / previous character   RT: next character
##   Back/View: big map    Start: Game Options    right stick: up/down scrolls the messages, left/right zooms the minimap

var _pad_wait := 0.0
var _trig := {}
var _pad_dev := 0
var _stick_dir := -1


## Is a window open (Cast menu, Options, big map)? Then it controls the controller.
func _overlay() -> Control:
	if pad_sheet:
		return pad_sheet_ui
	for ch in get_children():
		if ch is CastMenu or ch is OptionsDialog or ch is PadJoin:
			return ch
		# A dialog (for example teleport): then the controller goes to the dialog.
		if ch is Window and (ch as Window).visible:
			return self
	return null


## Main must not move the highlight around in the dungeon unless a window is open.
func pad_owns_input() -> bool:
	return _overlay() == null


func _pad_event(event: InputEvent) -> void:
	if pad_mode and _wheel_event(event):
		get_viewport().set_input_as_handled()
		return
	if not Pad.is_pad(event):
		# The triggers released: ready for the next press.
		var mo := event as InputEventJoypadMotion
		if mo != null and mo.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			_trig[mo.axis] = false
		return
	Pad.active = true
	_pad_dev = event.device
	if pad_sheet and _pad_sheet_event(event):
		get_viewport().set_input_as_handled()
		return
	if _overlay() != null:
		return
	if _pad_big_map(event):
		get_viewport().set_input_as_handled()
		return
	var big_open := big_map != null and is_instance_valid(big_map)
	var mo2 := event as InputEventJoypadMotion
	if mo2 != null:
		if mo2.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			if bool(_trig.get(mo2.axis, false)):
				return
			_trig[mo2.axis] = true
			get_viewport().set_input_as_handled()
			if mo2.axis == JOY_AXIS_TRIGGER_LEFT:
				if in_combat:
					var n := int(combat.call("_groups").size())
					if n > 0:
						_pad_group = (_pad_group + 1) % n
						combat.call("select_group", _pad_group)
				else:
					_prev_char()
			else:
				_next_char()
		elif mo2.axis == JOY_AXIS_RIGHT_Y and log_label != null:
			log_label.get_v_scroll_bar().value += 60.0 * signf(mo2.axis_value)
		elif mo2.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var sd := (0 if mo2.axis_value < 0 else 2) if mo2.axis == JOY_AXIS_LEFT_Y else (3 if mo2.axis_value < 0 else 1)
			if sd != _stick_dir:
				_stick_dir = sd
				_pad_go(sd)
		return
	var b := event as InputEventJoypadButton
	var act := Callable()
	var dirs := {JOY_BUTTON_DPAD_UP: 0, JOY_BUTTON_DPAD_RIGHT: 1, JOY_BUTTON_DPAD_DOWN: 2, JOY_BUTTON_DPAD_LEFT: 3}
	if dirs.has(b.button_index):
		get_viewport().set_input_as_handled()
		_pad_go(int(dirs[b.button_index]))
		return
	match b.button_index:
		JOY_BUTTON_A:
			if in_combat:
				act = _fight_button
			elif _pad_can_unlock():
				act = _chest_unlock
			elif _pad_chest_first():
				act = _open_key
			else:
				act = _interact
		JOY_BUTTON_B:
			if big_open:
				act = _close_big_map
			elif in_combat:
				act = func(): combat.call("set_mode", Game.active, "none")
		JOY_BUTTON_X:
			act = _spell_button
		JOY_BUTTON_Y:
			act = (func(): combat.call("set_mode", Game.active, "defend")) if in_combat else _pad_pickup
		JOY_BUTTON_LEFT_SHOULDER:
			act = _step.bind(3)
		JOY_BUTTON_RIGHT_SHOULDER:
			act = _step.bind(1)
		JOY_BUTTON_BACK:
			act = _toggle_big_map
		JOY_BUTTON_START:
			act = func(): _open_options()
		JOY_BUTTON_RIGHT_STICK:
			# R3: accept an offer to join you (otherwise next character).
			if in_combat and not (combat.get("join_offer") as Array).is_empty():
				act = func():
					combat.call("accept_join")
					_pad_update_prompts()
			else:
				act = _pad_join
		JOY_BUTTON_LEFT_STICK:
			if pad_mode:
				act = _pad_toggle_sheet
	if act.is_valid():
		get_viewport().set_input_as_handled()
		act.call()


var _pad_group := -1


## D-pad and left stick held down: walk/turn again and again, as when a key is held.
func _pad_move(delta: float) -> void:
	_wheel_tick(delta)
	_pad_pan_big_map(delta)
	_pad_mini_zoom()
	_pad_cross(delta)
	if wheel != null or not Pad.active or _overlay() != null:
		return
	var dev := _pad_dev
	var y := 0.0 if pad_mode else Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
	var x := 0.0 if pad_mode else Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
	if absf(x) < 0.5 and absf(y) < 0.5:
		_stick_dir = -1
	_pad_wait = maxf(0.0, _pad_wait - delta)
	if moving or _pad_wait > 0.0:
		return
	var dir := -1
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP) or y < -0.6:
		dir = 0
	elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN) or y > 0.6:
		dir = 2
	elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT) or x < -0.6:
		dir = 3
	elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT) or x > 0.6:
		dir = 1
	if dir < 0:
		return
	_pad_go(dir, 0.22)


## One step/one turn. If the button is held, it repeats after a short pause.
func _pad_go(dir: int, wait: float = 0.4) -> void:
	if moving:
		return
	_pad_wait = wait
	match dir:
		0:
			_step(0)
		2:
			_step(2)
		3:
			_turn(-1)
		1:
			_turn(1)


## Fire buffer n (0-9) for the selected character (MAINMOD2.BAS:4138-4158).
func _hotkey(n: int) -> void:
	if Game.party.is_empty():
		return
	var c := Game.active_char()
	if not c["alive"]:
		return
	var e := Game.buffer_entry(Game.active, n)
	if e.is_empty():
		msg(Lang.t("%s har intet på buffer %d. Højreklik på en besværgelse eller ting for at lægge den der.")
			% [c["name"], n + 1])
		return
	_use_entry(e)


func _update_hotkeys() -> void:
	if hot_btns.is_empty():
		return
	var c := Game.active_char()
	var keys := Game.hotkeys()
	for i in hot_btns.size():
		var b: Button = hot_btns[i]
		var e: Dictionary = keys[i] if i < keys.size() else {}
		b.disabled = e.is_empty()
		b.tooltip_text = ("%s: %s" % [c.get("name", ""), e["label"]]) if not e.is_empty() else Lang.t("(tom)")


## Companions that have turned on the party join the fight, or start one on this square.
func _companions_turned(foes: Array) -> void:
	if in_combat:
		combat.call("add_foes", foes)
	else:
		for i in foes.size():
			foes[i]["grp"] = i   # not the group it had when it was bound
		_start_combat(foes, false, false)


## Release (forced = false) or Attack (forced = true) from the companion's window. Kicking one out
## can make it turn on the party (cmdCompanion_Click and picCompanion_MouseDown, FRMCHAR3.BAS:252
## and 783). Returns true when the companion is no longer with its owner.
func _companion_let_go(c: Dictionary, m: Dictionary, forced: bool) -> bool:
	if moving or not c.get("companions", []).has(m):
		return false
	if forced and String(c.get("align", "")) == "good" and int(m.get("align", 1)) == 0:
		msg("It is against your ways to attack a Good companion.")
		return false
	var res := Game.companion_check(c, m, combat.get("monsters") if in_combat else [], forced)
	if String(res["msg"]) != "":
		msg(res["msg"])
	if res["refused"]:
		return false
	c["companions"].erase(m)
	if res["foe"].is_empty():
		msg("%s leaves the party." % Game.comp_name(m))
	else:
		_companions_turned([res["foe"]])
		if pad_sheet:
			_pad_toggle_sheet()   # the fight is under the sheet
	Game.save_game()
	return true


## The dead leave the party; the body stays here.
## timAilment (FRMDUNM.BAS:445-591): sounds, identification of monsters, water and quicksand, poison and
## disease, paralysis, the companions' binding and old age, for each in the party.
func _ailment_tick() -> void:
	if Game.party.is_empty() or Game.party_dead() or moving:
		return
	if not in_combat and Game.rng.randf() * 100.0 < 10.0:
		Sound.play(["SCURRY", "MOAN", "DSTSLAM"][Game.rng.randi_range(0, 2)])
	var fight: Array = combat.get("monsters") if in_combat else []
	var present := false
	for m in fight:
		if m["alive"]:
			present = true
	var flags := Levels.flags(level, Game.pos)
	for c in Game.alive_members():
		if in_combat:
			combat.call("_id_tick", c)
		var w := Game.water_tick(c, flags)
		if w != "":
			msg("[color=#b00000]%s[/color]" % w)
		var res := Game.companion_drift(fight, c)
		for t in res["msgs"]:
			msg(t)
		if not res["turned"].is_empty():
			_companions_turned(res["turned"])
	for t in Game.tick_ailments(present):
		msg(t)
	for t in Game.old_age_tick():
		msg(t)
	if flags & Levels.FOG and Game.rng.randf() * 100.0 < 25.0:
		Sound.play("FOG")
	# Water and quicksand are heard on every tick (FRMDUNM.BAS:586-591).
	if flags & (Levels.WATER | Levels.QUICKSAND):
		Sound.play("WATER" if Game.rng.randi_range(0, 1) == 0 else "WATER1")
	# The badly wounded call for help (FRMDUNM.BAS:594-603).
	for c in Game.alive_members():
		var cry := Game.help_cry(c)
		if cry != "":
			msg(cry)
	if Game.party_dead():
		if in_combat:
			return
		_wiped()
		return
	if not in_combat:
		_left_behind()
	_refresh_party()
	sheets.refresh()


## A chute or teleporter that lands somewhere you have never mapped: you know neither
## level, square nor direction (MODULE3.BAS:117).
func _lost_if_unmapped(d: int, p: Vector2i) -> void:
	if Game.explored_for(d).has("%d,%d" % [p.x, p.y]):
		return
	for c in Game.party:
		Game.become_lost(c)
	msg("You realize that you're completely lost...")


func _left_behind() -> void:
	var before: Array = combat.call("orders_snapshot") if in_combat else []
	var fallen := Game.drop_dead()
	if in_combat and not fallen.is_empty():
		# The party's numbers shift: the survivors keep their combat order (also a standing
		# spell).
		combat.call("orders_restore", before)
	if not fallen.is_empty():
		msg(Lang.t("[color=#c00000]%s er død. Liget ligger her.[/color]" if pad_mode
			else "[color=#c00000]%s er død. Liget ligger her (P = saml op).[/color]") % ", ".join(fallen))
		_refresh_party()


func _drop_body() -> void:
	if in_combat:
		return
	msg(Game.drop_body())
	_refresh_party()
	_update_labels()


## N: next character (like the original's "Select next Character").
func _prev_char() -> void:
	if Game.party.size() < 2:
		return
	Game.active = posmod(Game.active - 1, Game.party.size())
	msg(Lang.t("Valgt: %s.") % Game.party[Game.active]["name"])
	_pick_char(Game.active)


func _next_char() -> void:
	if Game.party.is_empty():
		return
	Game.active = (Game.active + 1) % Game.party.size()
	msg(Lang.t("Valgt: %s.") % Game.party[Game.active]["name"])
	_pick_char(Game.active)


func _show_chest() -> void:
	UI.clear(chest_panel)
	var ch := Game.chest_at(Game.depth, Game.pos)
	if ch.is_empty() or in_combat:
		chest_panel.visible = false
		combat.get_parent().get_node("Idle").visible = not in_combat
		return
	chest_panel.visible = true
	combat.get_parent().get_node("Idle").visible = false
	var kind := int(ch["kind"])
	var icon := "locked" if bool(ch["locked"]) else ("chest" if kind == 2 else "box")
	if compact:
		_show_chest_compact(ch, icon)
		return
	var title := UI.label(Game.chest_name(ch), 18, UI.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chest_panel.add_child(title)
	var tex := MordorPics.ui_texture(icon)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(90, 90)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if Display.hd else CanvasItem.TEXTURE_FILTER_NEAREST
		chest_panel.add_child(tr)
	var c := Game.active_char()
	if not c.has("name"):
		return
	# The original's box: the trap YOU think it is, how sure you are, and your chance.
	var tp := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(1.0, 1.0, 0.75)
	ts.set_content_margin_all(4)
	tp.add_theme_stylebox_override("panel", ts)
	tp.add_child(UI.label(Game.trap_display(c, ch), 15))
	chest_panel.add_child(tp)
	chest_panel.add_child(UI.wrap_label(Lang.t("%s ser på den. Prikker = hvor sikker; + * - = chancen for at ")
		% c["name"] + Lang.t("desarmere. N skifter karakter."), 12, UI.DIM))
	var btns := HFlowContainer.new()
	chest_panel.add_child(btns)
	btns.add_child(UI.button("Open (O)", _chest_open))
	if bool(ch["locked"]):
		var b := UI.button("Charm of Opening", _chest_unlock)
		b.disabled = _unlock_caster().is_empty()
		btns.add_child(b)
	btns.add_child(UI.button(Lang.t("Forlad"), _chest_leave))


## Fantasy UI: the chest as a small box at the top of the 3D picture, the buttons below the picture.
func _show_chest_compact(ch: Dictionary, icon: String) -> void:
	for b in chest_btns.get_children():
		b.queue_free()
	var row := UI.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chest_panel.add_child(row)
	var tex := MordorPics.ui_texture(icon)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(48, 48)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tr)
	var info := UI.vbox(2)
	row.add_child(info)
	info.add_child(_ol(UI.label(Game.chest_name(ch), 18)))
	var c := Game.active_char()
	if c.has("name"):
		info.add_child(_ol(UI.label(Game.trap_display(c, ch), 15), Color(1.0, 0.95, 0.6)))
		var help := _ol(UI.wrap_label(Lang.t("%s ser på den. Prikker = hvor sikker; + * - = chancen for at ")
			% c["name"] + Lang.t("desarmere." if pad_mode else "desarmere. N skifter karakter."), 12))
		chest_panel.add_child(help)
	# Controller: A opens (see the hint chip), and you leave the chest by walking on.
	if pad_mode:
		return
	chest_btns.add_child(UI.button("Open (O)", _chest_open))
	if bool(ch["locked"]):
		var b := UI.button("Charm of Opening", _chest_unlock)
		b.disabled = _unlock_caster().is_empty()
		chest_btns.add_child(b)
	chest_btns.add_child(UI.button(Lang.t("Forlad"), _chest_leave))


## O: in combat the selected one starts opening (takes rounds); friendly monsters become
## hostile ("attempting to open a monster's chest" is a hostile act).
func _open_key() -> void:
	var ch := Game.chest_at(Game.depth, Game.pos)
	if ch.is_empty():
		return
	if in_combat:
		if bool(ch["locked"]):
			msg(Lang.t("Kisten er magisk låst."))
			return
		combat.call("start_opening", Game.active)
		return
	if not chest_panel.visible:
		_show_chest()
	_chest_open()


func _open_from_combat(c: Dictionary) -> void:
	_do_open(c)


func _chest_open() -> void:
	_do_open(Game.active_char())


func _do_open(c: Dictionary) -> void:
	var ch := Game.chest_at(Game.depth, Game.pos)
	if ch.is_empty() or not c.has("name") or not c["alive"]:
		return
	var res := Game.open_attempt(c, ch)
	if String(res["text"]) != "":
		msg(String(res["text"]))
	if Game.party_dead():
		_wiped()
		return
	if bool(res["teleport"]):
		var dest := Levels.random_floor(level, Game.rng)
		if Game.party.size() > 1:
			# Only the opener disappears from the party.
			Game.strand(c, dest)
			msg(Lang.t("%s er væk fra gruppen.") % c["name"])
		else:
			_teleport_within(dest)
		Game.save_game()
		_after_chest_action()
		return
	_left_behind()
	if not bool(res["opened"]):
		_after_chest_action()
		return
	var found := Game.loot_chest(ch, c)
	Game.remove_chest(Game.depth, Game.pos)
	var key := "%d,%d" % [Game.pos.x, Game.pos.y]
	if chest_nodes.has(key):
		chest_nodes[key].queue_free()
		chest_nodes.erase(key)
	var share := int(ch["gold"]) / maxi(1, Game.alive_members().size())
	if share > 0:
		msg(Lang.t("[color=#0000c0]Jeres andel er %s guld![/color]") % Game.fmt(share))
	if found.is_empty():
		msg(Lang.t("%s åbner den – den er tom.") % c["name"])
	else:
		for line in found:
			msg(line)
	_after_chest_action()


## The teleport trap in a chest puts a lone opener down at a random place on the level. The square
## takes effect, and the room's monsters are met, as after a teleport square. Before, the room was just noted
## as the current one, so its monsters only showed up when you had been out and came back in.
func _teleport_within(p: Vector2i) -> void:
	_leave_fight()
	Game.pos = p
	rig.position = _cell_center(p)
	_reveal()
	_update_labels()
	_arrive(1)


## The fight's chest belongs to the room (the monsters guard it) and follows the party when it walks around in
## the room during combat. Before, it stayed on the square where the fight began: the victory then only gave
## the encounter's gold without a chest, and the chest was left forgotten behind.
func _move_combat_chest(from: Vector2i, to: Vector2i) -> void:
	var ch := Game.chest_at(Game.depth, from)
	if ch.is_empty() or not is_same(ch, combat.get("chest")):
		return
	if not Game.chest_at(Game.depth, to).is_empty():
		return
	Game.remove_chest(Game.depth, from)
	# Bypassing place_chest: the chest's age ("time") stays the same.
	Game.chests[Game.chest_key(Game.depth, to)] = ch
	var fk := "%d,%d" % [from.x, from.y]
	if chest_nodes.has(fk):
		var node: Node3D = chest_nodes[fk]
		chest_nodes.erase(fk)
		node.position = Vector3((to.x + 0.5) * CELL, 0, (to.y + 0.5) * CELL)
		chest_nodes["%d,%d" % [to.x, to.y]] = node


## The party is taken away from the room in the middle of a fight (teleport square, chute, teleport trap): the fight
## ends, and the monsters stay in their room, as when you walk away from them.
func _leave_fight() -> void:
	if in_combat:
		combat.call("carried_off")


func _unlock_caster() -> Dictionary:
	for c in Game.alive_members():
		for sid in Game.spells_for(c):
			var sp: Dictionary = DB.SPELLS[sid]
			if String(sp.get("type", "")) == "unlock" and int(c["mp"]) >= Game.spell_cost(c, sp):
				return {"c": c, "sid": sid}
	return {}


func _chest_unlock() -> void:
	var ch := Game.chest_at(Game.depth, Game.pos)
	var u := _unlock_caster()
	if ch.is_empty() or u.is_empty():
		return
	var c: Dictionary = u["c"]
	var sp: Dictionary = DB.SPELLS[u["sid"]]
	c["mp"] = int(c["mp"]) - Game.spell_cost(c, sp)
	ch["locked"] = false
	ch["unlocked"] = true
	Sound.play("MAGIC")
	msg(Lang.t("%s kaster %s – låsen springer op.") % [c["name"], sp["name"]])
	_after_chest_action()


func _chest_leave() -> void:
	chest_panel.visible = false
	combat.get_parent().get_node("Idle").visible = true
	msg(Lang.t("I lader kisten stå."))


func _after_chest_action() -> void:
	_refresh_party()
	_show_chest()
	_update_labels()
	Game.save_game()


# --- Combat ---------------------------------------------------------------

## may_chest = false: companions that turn on the party do not guard a chest.
func _start_combat(mons: Array, boss: bool, may_chest := true) -> void:
	in_combat = true
	chest_panel.visible = false
	_clear_hint()
	combat.get_parent().get_node("Idle").visible = false
	# As in the original the monsters guard their chest: it is in the room from the start.
	var ch := Game.chest_at(Game.depth, Game.pos)
	var room: Dictionary = Game.rooms.get(room_key, {}) if room_key != "" else {}
	var may_roll := room.is_empty() or not bool(room.get("chest_rolled", false))
	if ch.is_empty() and not boss and may_roll and may_chest:
		ch = Game.roll_container(mons, int(room.get("lair_mid", 0)))
		if not room.is_empty():
			room["chest_rolled"] = true
		if not ch.is_empty():
			Game.place_chest(Game.depth, Game.pos, ch)
			_add_chest(Game.pos)
	combat.call("start", mons, boss, Game.chest_at(Game.depth, Game.pos))
	_refresh_party()


func _on_combat_finished(result: String) -> void:
	in_combat = false
	combat.get_parent().get_node("Idle").visible = true
	steps_since_fight = 0
	if room_key != "" and result == "win":
		Game.room_cleared(room_key)
	elif room_key != "" and result == "flee":
		Game.room_survivors(room_key, combat.monsters)
	room_key = ""
	_refresh_party()
	match result:
		"dead":
			_wiped()
			return
		"boss":
			Game.boss_dead = true
			if boss_node:
				boss_node.queue_free()
			Game.save_game()
			Game.goto("victory", {})
			return
	_show_chest()
	_update_labels()
	Game.save_game()
	if _ui_pending:
		_ui_set(not Display.modern)

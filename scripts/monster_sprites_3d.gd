extends Node3D
## The monsters as animated figures in the 3D corridor during combat (the mod's own pictures in
## res://own_art/monsters). A monster with its own folder, m<ref>/m<ref>_<animation>_<nr>.png
## (ref = the monster's place in the original's table), uses it; otherwise the type's figure is used,
## monster_<type>_<animation>_<nr>.png. One figure per monster group,
## at most four. Types without pictures are not shown here, only in the combat window as before.
## Hangs on dungeon.rig (the middle of the square, turns with the party), so the figures stand in front of the camera.

const DIR := "res://own_art/monsters"
const ANIMS := {"idle": 180, "attack": 90, "hit": 80, "death": 120}   # ms per frame
## Monsters with walk pictures have more frames per animation, so each one is shown for a shorter time.
const FULL_ANIMS := {"idle": 120, "walk_forward": 60, "walk_side": 60, "attack": 70, "hit": 80, "death": 110}
## The wall ahead is only 1 m from the middle of the square. The camera stands far back in the square
## (dungeon.CAM_BACK), and the monsters stand closer than the wall, so there is floor behind their feet
## and they do not seem to hang on the wall.
## A flinch and a whole strike must fit in one combat round, with this much to spare (s). When the rounds
## come faster (Combat Speed), those two animations are played just as much faster.
const ROUND_AIR := 0.07
const STAND := 0.58           # m in front of the middle of the square; closer, and the feet are cut off
const LAG_SPEED := 2.5        # m/s: how fast a walking monster catches up with its place
const LAG_SIDE := 0.6         # m: how far it may trail to the side (the walls are 1 m away)
const LAG_BACK := 0.8         # m: how far it may trail when the party steps back
## A peaceful monster stays where it is when the party turns or walks. When the fight begins, one with
## walk pictures walks to its place in front of the party, around the middle of the square.
## It runs: this is much faster than the steps it takes when the party moves in a fight.
const WALK_TURN := 4.0        # rad/s around the party
const WALK_IN := 7.0          # m/s through the room
const WALK_MAX := 0.9         # s: the longest run through the room
const WALK_FEET := 2.5        # how much faster the feet move than in a normal walk
const WALK_SQUARES := 12      # from farther away it is just there, like monsters that cannot walk
const WALK_HOLD := 3.0        # s: the longest time the next round waits for it
const ROUND_TIME := 1.0       # s: a combat round at normal speed (combat.ROUND_TIME)
const CELL := 2.0             # m: a square (dungeon.CELL)
const WALL_AIR := 0.04        # m between a figure and a wall
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]   # as Game.DIRS
const MAX_GROUPS := 4
const HEIGHT := 1.3           # a medium-sized figure (msize 2) in meters
const SIZE_SCALE := [0.7, 0.85, 1.0, 1.15, 1.3, 1.5]
const FLOOR_Y := -1.0         # rig is at eye height (dungeon.EYE)
const MIN_FALL := 0.4         # a dead body never gets smaller than this part of its size
const SHADOW := 0.85          # how dark the shadow on the floor is
const BASE_PX := 8            # the figure's feet stand this many pixels above the bottom edge of the picture

static var _frames := {}      # "type:anim" -> Array[Texture2D]

var combat: Node             # the combat window (combat.gd)
## Is the side `dir` of the square open, with no wall or door? func(square: Vector2i, dir: int) -> bool
var open_fn: Callable
var _was_on := false
var _rig_seen := false       # is _rig_last valid?
var _rig_last := Transform3D()
var _rig_moving := false     # did the party move or turn in this frame?
var _lag := Vector3.ZERO     # how far the walking monsters are behind their place (rig space)
var _groups := {}            # grp -> {sprite, art, anim, t, frame, hp, alive, gone}


## The pictures for a figure. `art` is "t<type>" (the type's figure) or "m<ref>" (the monster's own).
static func frames(art: String, anim: String) -> Array:
	var key := "%s:%s" % [art, anim]
	if _frames.has(key):
		return _frames[key]
	var out: Array = []
	for i in 32:
		var p := ""
		if art.begins_with("m"):
			p = DIR.path_join("%s/%s_%s_%d.png" % [art, art, anim, i])
		else:
			p = DIR.path_join("monster_%s_%s_%d.png" % [art.substr(1), anim, i])
		if not ResourceLoader.exists(p):
			break
		out.append(load(p))
	_frames[key] = out
	return out


static var _half := {}   # art -> half width in pixels from the picture's middle (the visible subject)


## How wide the figure's subject actually is: from the picture's middle out to the outermost visible pixel
## (in all the idle pictures). Wide creatures like spiders fill the whole picture.
static func half_px(art: String, anim := "idle") -> float:
	var key := art + ":" + anim
	if _half.has(key):
		return _half[key]
	var hw := 96.0
	var fr := frames(art, anim)
	if not fr.is_empty():
		hw = 0.0
		for t in fr:
			var img: Image = (t as Texture2D).get_image()
			if img == null:
				continue
			if img.is_compressed():
				img.decompress()
			var r := img.get_used_rect()
			var c := img.get_width() / 2.0
			hw = maxf(hw, maxf(c - r.position.x, r.end.x - c))
		if hw <= 0.0:
			hw = 96.0
	_half[key] = hw
	return hw


## Types where the type's figure only fits some of the monsters: the name must contain one of
## the words (for example the animals' figure is a bear, so a Giant Owl gets no figure until it gets its own).
const TYPE_FITS := {
	1: ["Ooze", "Slime", "Goo", "Muck", "Mire", "Clean", "Jubilex", "Mold", "Jelly", "Pudding", "Fungus"],
	4: ["Mist", "Air", "Wisp", "Wind", "Vapor", "Cloud"],
	5: ["Snake", "Serpent", "Viper", "Asp", "Rattle", "Python", "Cobra", "Adder", "Mamba"],
	7: ["Bear"],
	8: ["Spider"],
	9: ["Skeleton", "Zombie", "Corpse", "Bones"],
	10: ["Frog", "Toad"],
	11: ["Golem"],
	12: ["Minotaur"],
	13: ["Werewolf", "Wolf"],
}


## Does the type's figure fit the monster?
static func type_fits(m: Dictionary) -> bool:
	var t := int(m.get("mtype", -1))
	if not TYPE_FITS.has(t):
		return true
	var nm := String(m.get("name_en", m.get("name", ""))).to_lower()
	for w in TYPE_FITS[t]:
		if nm.contains(String(w).to_lower()):
			return true
	return false


## Is the monster not recognised yet (fog, or the party thinks it is another monster)?
static func unidentified(m: Dictionary) -> bool:
	return bool(m.get("fogged", false)) or (m.has("shown") and String(m["shown"]) != String(m["name"]))


## The monster the party thinks it sees (looked up by name), or {}.
static func shown_monster(m: Dictionary) -> Dictionary:
	var nm := String(m.get("shown", ""))
	for t in Game.monster_table():
		if String(t.get("name", "")) == nm:
			return t
	return {}


## Which figure a monster gets: its own, the type's (if it fits), or "" (no figure).
## Not recognised: in fog the type's general figure. If the party thinks it is another monster,
## that monster's figure is shown (or the type's, if it fits the name), so the picture fits the name
## and does not give away what it really is (before: a Kæmperavn could show as a bear).
static func art_for(m: Dictionary) -> String:
	if unidentified(m):
		var tt := int(m.get("mtype", -1))
		var has_type := tt >= 0 and not frames("t%d" % tt, "idle").is_empty()
		if bool(m.get("fogged", false)):
			return "t%d" % tt if has_type else ""
		var sm := shown_monster(m)
		var sref := int(sm.get("ref", -1))
		if sref >= 0 and not frames("m%d" % sref, "idle").is_empty():
			return "m%d" % sref
		if sm.is_empty():
			return "t%d" % tt if has_type else ""
		var st := int(sm.get("mtype", tt))
		if st >= 0 and type_fits(sm) and not frames("t%d" % st, "idle").is_empty():
			return "t%d" % st
		return ""
	var ref := int(m.get("ref", -1))
	if ref >= 0 and not frames("m%d" % ref, "idle").is_empty():
		return "m%d" % ref
	var t := int(m.get("mtype", -1))
	if t >= 0 and type_fits(m) and not frames("t%d" % t, "idle").is_empty():
		return "t%d" % t
	return ""


func _ready() -> void:
	if combat != null and combat.has_signal("monster_acted"):
		combat.connect("monster_acted", _on_acted)
	if combat != null and combat.has_signal("monster_landed"):
		combat.connect("monster_landed", _on_landed)
	if combat != null and combat.has_signal("monster_hurt"):
		combat.connect("monster_hurt", _on_hurt)


func _process(delta: float) -> void:
	_update(delta)


func _update(delta: float) -> void:
	var on: bool = Display.monsters3d and combat != null and combat.visible and not combat.monsters.is_empty()
	if not on:
		_was_on = false
		if not _groups.is_empty():
			_after_fight(delta)
		return
	if not _was_on:
		# New fight: leftovers from the previous one (for example dead ones that were fading) are removed, otherwise
		# a new group could inherit the old, invisible figure.
		_was_on = true
		_rig_seen = false
		_lag = Vector3.ZERO
		clear()
	_watch_rig(delta)
	_walk_on(delta)
	_sync(delta)
	for g in _groups:
		_animate(_groups[g], delta)
	_hide_close()


## The fight is over: groups killed in the last strike get to fall over; the rest disappear.
func _after_fight(delta: float) -> void:
	if combat == null or not Display.monsters3d:
		clear()
		return
	for g in _groups.keys():
		var st: Dictionary = _groups[g]
		if String(st["anim"]) != "death":
			var dead := true
			var joined := false
			for m in combat.monsters:
				if int(m.get("grp", 0)) == int(g):
					if m["alive"]:
						dead = false
					elif bool(m.get("joined", false)):
						joined = true
			if dead and joined:
				# The group joined you: it just leaves, it does not die.
				(st["sprite"] as Node).queue_free()
				_groups.erase(g)
				continue
			if dead and int(st["alive"]) > 0:
				st["alive"] = 0
				_play(st, "death")
		_stop_walk(st)
		_pin(st["sprite"], true)
		if String(st["anim"]) != "death" or float(st["gone"]) >= 2.0:
			(st["sprite"] as Node).queue_free()
			_groups.erase(g)
		else:
			_animate(st, delta)


## A pinned figure you have turned away from can end up right in front of or behind
## the camera; then it is hidden instead of filling the whole picture.
func _hide_close() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	for g in _groups:
		var spr: Sprite3D = _groups[g]["sprite"]
		var to := spr.global_position + Vector3(0, 0.7, 0) - cam.global_position
		to.y = 0.0
		if spr.get_parent() == self:
			spr.visible = true
			if not (_groups[g]["walk"] as Dictionary).is_empty():
				# It comes from behind, past the camera: fade in instead of popping up.
				spr.modulate.a = clampf((to.length() - 0.7) / 0.25, 0.0, 1.0)
			continue
		spr.visible = to.length() > 0.9 and to.normalized().dot(Vector3(fwd.x, 0, fwd.z).normalized()) > 0.3


## Does this figure have its own walk pictures?
static func can_walk(art: String) -> bool:
	return not frames(art, "walk_forward").is_empty() and not frames(art, "walk_side").is_empty()


static func frame_ms(art: String, anim: String) -> int:
	return int((FULL_ANIMS if can_walk(art) else ANIMS).get(anim, 150))


## The monsters stay in front of the party, so they walk when the party does. Party forward: the
## monster backs away (walk_forward in reverse). Party back: it follows (walk_forward). Party turns
## or sidesteps: it walks sideways to get in front again (walk_side goes right, mirrored = left).
## It trails a little and catches up, so the steps can be seen although the party moves quickly.
func _watch_rig(delta: float) -> void:
	_lag = _lag.move_toward(Vector3.ZERO, LAG_SPEED * delta)
	_rig_moving = false
	var rig := get_parent() as Node3D
	if rig == null:
		return
	var now := rig.transform
	var last := _rig_last
	_rig_last = now
	if not _rig_seen:
		_rig_seen = true
		return
	var d := now.basis.inverse() * (now.origin - last.origin)
	var turn := wrapf(now.basis.get_euler().y - last.basis.get_euler().y, -PI, PI)
	if d.length() > 1.8:
		for g in _groups:
			_stop_walk(_groups[g])
	elif d.length() >= 0.001:
		for g in _groups:
			if not (_groups[g]["walk"] as Dictionary).is_empty():
				_groups[g]["walk"]["stale"] = true   # find the way again when the party stands still
	if d.length() > 1.8 or absf(turn) > 1.4:
		return   # teleported or spun by a square: nobody walked
	if absf(turn) < 0.001 and d.length() < 0.001:
		return
	_rig_moving = true
	if absf(turn) >= 0.001:
		_turn_walks(turn)
		_lag = Vector3(clampf(_lag.x + STAND * turn, -LAG_SIDE, LAG_SIDE), 0, 0)
		_walk_all("walk_side", false, turn > 0.0)
	elif absf(d.x) > absf(d.z):
		_lag = Vector3(clampf(_lag.x - d.x, -LAG_SIDE, LAG_SIDE), 0, 0)
		_walk_all("walk_side", false, d.x < 0.0)
	else:
		if d.z > 0.0:
			_lag.z = maxf(_lag.z - d.z, -LAG_BACK)
		_walk_all("walk_forward", d.z < 0.0, false)


func _walk_all(anim: String, reverse: bool, mirrored: bool) -> void:
	for g in _groups:
		var st: Dictionary = _groups[g]
		if not bool(st.get("follow", false)) or not can_walk(String(st["art"])):
			continue
		if not (st["walk"] as Dictionary).is_empty():
			continue   # on its way already
		var cur := String(st["anim"])
		if cur != "idle" and not cur.begins_with("walk"):
			continue   # an attack, a hit or a death is shown to the end
		if cur == anim and bool(st["rev"]) == reverse and (st["sprite"] as Sprite3D).flip_h == mirrored:
			continue
		_play(st, anim, reverse, mirrored)


## Where a point in the square is, seen from the middle: the angle (0 = straight ahead, right is
## positive) and the distance.
static func _polar(p: Vector3) -> Vector2:
	return Vector2(atan2(p.x, -p.z), Vector2(p.x, p.z).length())


static func _square(world: Vector3) -> Vector2i:
	return Vector2i(floori(world.x / CELL), floori(world.z / CELL))


func _is_open(sq: Vector2i, dir: int) -> bool:
	return open_fn.is_valid() and bool(open_fn.call(sq, dir))


## The way from one square to another through open sides: the middle of each side it goes through.
## Null if there is no way, or if it is too long.
func _way(from: Vector2i, to: Vector2i) -> Variant:
	var came := {from: -1}
	var queue := [[from, 0]]
	while not queue.is_empty() and not came.has(to):
		var at: Array = queue.pop_front()
		if int(at[1]) >= WALK_SQUARES:
			continue
		for dir in 4:
			var next: Vector2i = (at[0] as Vector2i) + DIRS[dir]
			if not came.has(next) and _is_open(at[0], dir):
				came[next] = dir
				queue.append([next, int(at[1]) + 1])
	if not came.has(to):
		return null
	var out := []
	var sq := to
	while sq != from:
		var back: Vector2i = sq - DIRS[int(came[sq])]
		out.push_front(Vector3((sq.x + back.x + 1) * CELL / 2.0, 0, (sq.y + back.y + 1) * CELL / 2.0))
		sq = back
	return out


## The fight begins, and the monster stands at `from` instead of at its place: run there. First through
## the room to the party's square, never through a wall, then around the party.
## walk = {path: points in the world, run: m along it, long: its length, speed: m/s; then, from the end
## of the path, turn, dist: what is left of the way around the party, left: s; age: s; world: where it is}
func _start_walk(st: Dictionary, from: Vector3, place: Vector3) -> void:
	var age := float((st["walk"] as Dictionary).get("age", 0.0))
	_stop_walk(st)
	if Vector2(from.x - place.x, from.z - place.z).length() < 0.08:
		return
	var world := to_global(from)
	var path := []
	var length := 0.0
	var here := _square(global_position)
	if _square(world) != here:
		var way: Variant = _way(_square(world), here)
		if way == null:
			return
		path = [world]
		for p in way:
			path.append(Vector3(p.x, world.y, p.z))
			length += (path[-1] as Vector3).distance_to(path[-2])
		from = to_local(path[-1])
	var a := _polar(from)
	var b := _polar(place)
	var turn := wrapf(a.x - b.x, -PI, PI)
	var dist := a.y - b.y
	st["walk"] = {"path": path, "run": 0.0, "long": length, "speed": maxf(WALK_IN, length / WALK_MAX),
		"turn": turn, "dist": dist, "left": _walk_time(String(st["art"]), turn, dist),
		"age": age, "world": world, "stale": false}


## Whole walk cycles, so the last step ends close to the idle pose.
static func _walk_time(art: String, turn: float, dist: float) -> float:
	var cycle := frame_ms(art, "walk_side") * frames(art, "walk_side").size() / 1000.0 / WALK_FEET
	return maxf(1.0, roundf(maxf(absf(turn) / WALK_TURN, absf(dist) / WALK_IN) / cycle)) * cycle


## The party turns: a monster on its way stays where it is in the corridor, so its way changes.
func _turn_walks(turn: float) -> void:
	for g in _groups:
		var w: Dictionary = _groups[g]["walk"]
		if not w.is_empty():
			w["turn"] = wrapf(float(w["turn"]) + turn, -PI, PI)
			w["left"] = maxf(float(w["left"]), absf(float(w["turn"])) / WALK_TURN)


## One frame of the way. An attack or a hit is shown to the end first. The next round waits, so the
## first blows fall when the monster has arrived.
func _walk_on(delta: float) -> void:
	var wait := 0.0
	for g in _groups:
		var st: Dictionary = _groups[g]
		var w: Dictionary = st["walk"]
		if w.is_empty():
			continue
		w["age"] = float(w["age"]) + delta
		var cur := String(st["anim"])
		if not bool(w["stale"]) and (cur == "idle" or cur.begins_with("walk")):
			var side := true
			var reverse := false
			var mirrored := false
			if float(w["run"]) < float(w["long"]):
				var was := _along(w["path"], float(w["run"]))
				w["run"] = minf(float(w["run"]) + float(w["speed"]) * delta, float(w["long"]))
				var v := global_transform.basis.inverse() * (_along(w["path"], float(w["run"])) - was)
				side = absf(v.x) >= absf(v.z)
				reverse = not side and v.z < 0.0
				mirrored = side and v.x < 0.0
			else:
				var k := minf(delta / maxf(float(w["left"]), 0.001), 1.0)
				side = absf(float(w["turn"])) * STAND >= absf(float(w["dist"]))
				reverse = not side and float(w["dist"]) < 0.0
				mirrored = side and float(w["turn"]) > 0.0
				w["turn"] = float(w["turn"]) * (1.0 - k)
				w["dist"] = float(w["dist"]) * (1.0 - k)
				w["left"] = float(w["left"]) - delta
				if float(w["left"]) <= 0.001 and _lag.length() < 0.02:
					_stop_walk(st)
					_play(st, "idle")
					continue
			var anim := "walk_side" if side else "walk_forward"
			if cur != anim or bool(st["rev"]) != reverse or (st["sprite"] as Sprite3D).flip_h != mirrored:
				_play(st, anim, reverse, mirrored)
		if float(w["age"]) < WALK_HOLD:
			wait = maxf(wait, (float(w["long"]) - float(w["run"])) / float(w["speed"]) + float(w["left"]) + 0.05)
	if wait > 0.0 and combat.has_method("hold_round"):
		combat.call("hold_round", wait)


func _stop_walk(st: Dictionary) -> void:
	if not (st["walk"] as Dictionary).is_empty():
		st["walk"] = {}
		(st["sprite"] as Sprite3D).modulate.a = 1.0


## The point `run` metres along the path.
static func _along(path: Array, run: float) -> Vector3:
	for i in range(1, path.size()):
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var d := a.distance_to(b)
		if run <= d:
			return a.lerp(b, run / maxf(d, 0.0001))
		run -= d
	return path[-1]


## Where the monster is on its way to `place`.
func _walk_pos(w: Dictionary, place: Vector3) -> Vector3:
	if float(w["run"]) < float(w["long"]):
		return to_local(_along(w["path"], float(w["run"])))
	var b := _polar(place)
	var a := b.x + float(w["turn"])
	var r := b.y + float(w["dist"])
	return Vector3(sin(a) * r, place.y, -cos(a) * r)


## Half the width of the figure in the world. A walking figure is often wider than a standing one; it
## changes little by little, so the figure does not jump.
func _half_width(st: Dictionary, delta: float) -> float:
	var spr: Sprite3D = st["sprite"]
	var walks := String(st["anim"]).begins_with("walk")
	var want := half_px(String(st["art"]), "walk_side" if walks else "idle") * spr.pixel_size
	st["half"] = move_toward(float(st.get("half", want)), want, 1.5 * delta)
	return float(st["half"]) * spr.scale.x


## Move a point in the world away from the walls and doors of its square, so the figure is not inside
## them. The figure is flat and always turned like the picture on the screen.
func _clear_of_walls(world: Vector3, half: float) -> Vector3:
	if not open_fn.is_valid():
		return world
	var sq := _square(world)
	var flat := global_transform.basis.x
	var x := _between(world.x - (sq.x + 0.5) * CELL, absf(flat.x) * half, _is_open(sq, 3), _is_open(sq, 1))
	var z := _between(world.z - (sq.y + 0.5) * CELL, absf(flat.z) * half, _is_open(sq, 0), _is_open(sq, 2))
	return Vector3((sq.x + 0.5) * CELL + x, world.y, (sq.y + 0.5) * CELL + z)


static func _between(at: float, half: float, open_low: bool, open_high: bool) -> float:
	var room := CELL / 2.0 - WALL_AIR - half
	if not open_low and not open_high and room < 0.0:
		return 0.0
	if not open_low:
		at = maxf(at, -room)
	if not open_high:
		at = minf(at, room)
	return at

func clear() -> void:
	for g in _groups:
		(_groups[g]["sprite"] as Node).queue_free()
	_groups.clear()


## Which groups are in the fight, and what has happened to them since last time.
## Which monster group (grp) stands where you click in the 3D picture (coordinates in
## the SubViewport)? -1 if none. The front figure wins if two overlap.
func group_at(at: Vector2, cam: Camera3D) -> int:
	var best := -1
	var best_d := INF
	for g in _groups:
		var st: Dictionary = _groups[g]
		if int(st.get("alive", 0)) <= 0:
			continue
		var spr: Sprite3D = st["sprite"]
		if not is_instance_valid(spr) or not spr.is_inside_tree() or not spr.visible:
			continue
		var box := spr.get_aabb()
		var xf := spr.global_transform
		var rect := Rect2()
		var first := true
		var behind := false
		for i in 8:
			var wp := xf * box.get_endpoint(i)
			if cam.is_position_behind(wp):
				behind = true
				break
			var sp := cam.unproject_position(wp)
			if first:
				rect = Rect2(sp, Vector2.ZERO)
				first = false
			else:
				rect = rect.expand(sp)
		if behind or not rect.has_point(at):
			continue
		var d := cam.global_position.distance_to(xf.origin)
		if d < best_d:
			best_d = d
			best = int(g)
	return best


func _sync(delta := 0.0) -> void:
	var info := {}
	var order: Array = []
	for m in combat.monsters:
		var g := int(m.get("grp", 0))
		if not info.has(g):
			info[g] = {"art": art_for(m), "msize": int(m.get("msize", 2)), "hp": 0, "alive": 0, "joined": 0}
			order.append(g)
		if bool(m.get("joined", false)):
			info[g]["joined"] += 1
		if m["alive"]:
			info[g]["hp"] += maxi(0, int(m.get("hp", 0)))
			info[g]["alive"] += 1
	var shown: Array = []
	for g in order:
		# A group that has gone with you disappears right away (no death animation).
		if String(info[g]["art"]) != "" and (int(info[g]["alive"]) > 0
				or (_groups.has(g) and int(info[g]["joined"]) == 0)):
			shown.append(g)
		if shown.size() >= MAX_GROUPS:
			break
	for g in _groups.keys():
		if not shown.has(g):
			(_groups[g]["sprite"] as Node).queue_free()
			_groups.erase(g)
	var layout := _layout(shown, info)
	for i in shown.size():
		var g: int = shown[i]
		var d: Dictionary = info[g]
		if _groups.has(g) and String(_groups[g]["anim"]) == "death" and int(d["alive"]) > 0:
			# The group is alive (again): start over with a fresh figure.
			(_groups[g]["sprite"] as Node).queue_free()
			_groups.erase(g)
		var stood: Sprite3D = null
		var was_home := Vector3.ZERO
		if _groups.has(g) and String(_groups[g]["art"]) != String(d["art"]):
			# Recognised (or no longer): switch to the right figure.
			stood = _groups[g]["sprite"]
			was_home = _groups[g]["home"]
			_groups.erase(g)
		if not _groups.has(g):
			_groups[g] = _make(String(d["art"]), int(d["msize"]), int(d["hp"]), int(d["alive"]))
		var st: Dictionary = _groups[g]
		var spr: Sprite3D = st["sprite"]
		if stood != null:
			if stood.get_parent() != self and can_walk(String(d["art"])):
				# The right figure takes over where the wrong one stood, and can walk from there.
				_pin(spr, true)
				spr.global_position = stood.global_position
				st["home"] = was_home
				spr.scale = stood.scale
			stood.queue_free()
		# Living monsters that can attack stand in front of the party and follow along when you turn.
		# The dead and peaceful stay where they are in the corridor.
		var follow := int(d["alive"]) > 0 and (bool(combat.hostile) or bool(combat.fighting))
		var from := to_local(spr.global_position)
		var starts := follow and spr.get_parent() != self
		if starts:
			_pin(spr, false)
		if not follow and not (st["walk"] as Dictionary).is_empty():
			# It dies on its way, or the party stops fighting: it stays where it got to.
			_stop_walk(st)
			_pin(spr, true)
			st["home"] = spr.global_position
		if spr.get_parent() == self:
			# Side by side across the square; every other one a little further back. Placed before a
			# figure is pinned in the corridor, so it stands on the floor and does not float at eye height.
			var lay: Array = layout[i]
			spr.scale = Vector3.ONE * float(lay[1])
			# Almost the same depth for all, so the sizes can be compared (every other one 0.15 m
			# further back). All must stand inside the square: the wall in front is 1 m ahead, and a
			# figure behind it was hidden.
			spr.position = Vector3(float(lay[0]), FLOOR_Y, -STAND - (0.15 if i % 2 == 1 else 0.0))
			if follow and can_walk(String(d["art"])):
				if starts:
					_start_walk(st, from, spr.position)
				elif bool((st["walk"] as Dictionary).get("stale", false)) and not _rig_moving:
					_start_walk(st, to_local(st["walk"]["world"]), spr.position)
				var w: Dictionary = st["walk"]
				if w.is_empty():
					spr.position += _lag
				elif bool(w["stale"]):
					spr.global_position = w["world"]
				else:
					spr.position = _walk_pos(w, spr.position)
					w["world"] = spr.global_position
			if not follow:
				st["home"] = spr.global_position
			elif can_walk(String(d["art"])):
				spr.global_position = _clear_of_walls(spr.global_position, _half_width(st, delta))
		elif int(d["alive"]) > 0:
			# Peaceful: it stays, but when the party turns, the figure turns too, and could cut into a wall.
			spr.global_position = _clear_of_walls(st["home"], _half_width(st, delta))
		_pin(spr, not follow)
		st["follow"] = follow
		if not follow and String(st["anim"]).begins_with("walk"):
			_play(st, "idle")
		if int(d["alive"]) == 0 and int(st["alive"]) > 0:
			_play(st, "death")
		elif int(d["hp"]) < int(st["hp"]) and String(st["anim"]) != "death":
			_flinch(st)
		st["hp"] = int(d["hp"])
		st["alive"] = int(d["alive"])


## Side by side across the square, within the walls (they are 1 m out to each side).
## Each figure gets room by its subject's actual width; if there is not room for all, they are made
## smaller. Returns [x, scale] for each group.
const ROOM_W := 1.9   # a little air to the walls


func _layout(shown: Array, info: Dictionary) -> Array:
	var n := shown.size()
	var k := 1.0 if n <= 2 else (0.85 if n == 3 else 0.75)
	var widths: Array = []
	var total := 0.0
	for g in shown:
		var d: Dictionary = info[g]
		var ps := HEIGHT * float(SIZE_SCALE[clampi(int(d["msize"]), 0, 5)]) / 256.0
		var w := 2.0 * half_px(String(d["art"])) * ps
		widths.append(w)
		total += w
	var s := minf(k, ROOM_W / maxf(total, 0.001))
	var out: Array = []
	if n == 1:
		return [[0.0, s]]
	# If there is air left over, it is shared between the figures.
	var gap := (ROOM_W - total * s) / float(n - 1) if total * s < ROOM_W else 0.0
	var x := -ROOM_W / 2.0
	for i in n:
		var w: float = float(widths[i]) * s
		out.append([x + w / 2.0, s])
		x += w + gap
	return out


## Pin the figure in the corridor (moved from the camera's rig to the world) or let it follow along again.
func _pin(spr: Sprite3D, fixed: bool) -> void:
	var world := get_parent().get_parent() if get_parent() != null else null
	if fixed and spr.get_parent() == self and world != null:
		spr.reparent(world, true)
	elif not fixed and spr.get_parent() != self:
		spr.reparent(self, false)


func _make(art: String, msize: int, hp: int, alive: int) -> Dictionary:
	var spr := Sprite3D.new()
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.shaded = false
	spr.modulate = Color(0.92, 0.86, 0.8)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	spr.pixel_size = HEIGHT * float(SIZE_SCALE[clampi(msize, 0, 5)]) / 256.0
	spr.centered = true
	spr.offset = Vector2(0, 128 - BASE_PX)
	add_child(spr)
	var shadow := _make_shadow(spr, art)
	var st := {"sprite": spr, "shadow": shadow, "art": art, "anim": "idle", "t": randf() * 0.5, "frame": 0,
		"hp": hp, "alive": alive, "gone": 0.0, "rev": false, "next": "", "sure": false, "follow": false, "walk": {},
		"home": Vector3.ZERO}
	for a in FULL_ANIMS:
		frames(art, a)   # load everything now, not in the middle of a step
	_show(st)
	return st


static var _feet := {}   # art -> [middle, width] in pixels of what touches the floor


## Where the figure touches the floor: the middle (from the middle of the picture) and the width of
## the lowest part of the first idle picture. The shadow is placed after it.
static func feet_px(art: String) -> Array:
	if _feet.has(art):
		return _feet[art]
	var out := [0.0, 120.0]
	var fr := frames(art, "idle")
	var img: Image = null if fr.is_empty() else (fr[0] as Texture2D).get_image()
	if img != null:
		if img.is_compressed():
			img = img.duplicate()
			img.decompress()
		var used := img.get_used_rect()
		var h := mini(48, used.size.y)
		if h > 0:
			var low := img.get_region(Rect2i(0, used.end.y - h, img.get_width(), h)).get_used_rect()
			out = [low.get_center().x - img.get_width() / 2.0, float(low.size.x)]
	_feet[art] = out
	return out


static var _shadow_tex: Texture2D

## Soft, dark shadow flat on the floor under the figure, so it stands on the floor and does not seem
## to float. Hangs on the figure and follows along, also when it is pinned in the corridor.
func _make_shadow(spr: Sprite3D, art: String) -> MeshInstance3D:
	if _shadow_tex == null:
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0, 1))
		gr.set_color(1, Color(0, 0, 0, 0))
		gr.add_point(0.55, Color(0, 0, 0, 0.9))
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 128
		gt.height = 128
		_shadow_tex = gt
	var feet := feet_px(art)
	var w := spr.pixel_size * float(feet[1]) * 1.35
	var q := QuadMesh.new()
	q.size = Vector2(w, clampf(w * 0.5, 0.25, 0.5))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _shadow_tex
	mat.albedo_color = Color(0, 0, 0, SHADOW)
	mat.render_priority = -1          # drawn before the figure so it does not cover the feet
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(-90, 0, 0)
	mi.position = Vector3(float(feet[0]) * spr.pixel_size, 0.02, 0)   # a little above the floor, otherwise the floor hides it
	spr.add_child(mi)
	return mi


func _play(st: Dictionary, anim: String, reverse := false, mirrored := false) -> void:
	if frames(String(st["art"]), anim).is_empty():
		return
	st["anim"] = anim
	st["next"] = ""
	st["sure"] = false
	st["t"] = 0.0
	st["frame"] = 0
	if anim == "death":
		_plan_fall(st)
	st["rev"] = reverse
	(st["sprite"] as Sprite3D).flip_h = mirrored
	_show(st)


func _on_acted(grp: int) -> void:
	if not _groups.has(grp):
		return
	var st: Dictionary = _groups[grp]
	if String(st["anim"]) in ["idle", "hit", "walk_forward", "walk_side"] and String(st["next"]) == "":
		_play(st, "attack")


## The strike hits: it is shown to the end, no matter how often the party hits the group meanwhile.
func _on_landed(grp: int) -> void:
	if _groups.has(grp) and String(_groups[grp]["anim"]) == "attack":
		_groups[grp]["sure"] = true


## The party hit the group. A whole round is settled at once, so a lone group is often hit in the same
## moment as it strikes. A strike that misses gives way to the flinch. One that hits comes right after
## the flinch, or goes on if it has begun (the slash and the flash still show the party's hit).
func _flinch(st: Dictionary) -> void:
	if String(st["next"]) != "":
		return
	var sure := bool(st["sure"])
	if sure and float(st["t"]) > 0.0:
		return
	_play(st, "hit")
	if sure:
		if String(st["anim"]) == "hit":
			st["next"] = "attack"
		else:
			st["sure"] = true   # no hit pictures: the strike goes on


## How much faster than normal the flinch and the strike are played at the chosen combat speed (1 = normal).
static func _strike_rate(art: String) -> float:
	var ms := 0
	for a in ["hit", "attack"]:
		ms += frame_ms(art, a) * frames(art, a).size()
	return maxf(1.0, ms / 1000.0 / (Display.combat_round_time(ROUND_TIME) - ROUND_AIR))


func _animate(st: Dictionary, delta: float) -> void:
	var anim := String(st["anim"])
	var fr: Array = frames(String(st["art"]), anim)
	if fr.is_empty():
		return
	st["t"] = float(st["t"]) + delta
	var step := float(frame_ms(String(st["art"]), anim)) / 1000.0
	if anim == "attack" or anim == "hit":
		step /= _strike_rate(String(st["art"]))
	if anim.begins_with("walk") and not (st["walk"] as Dictionary).is_empty():
		step /= WALK_FEET
	var f := int(float(st["t"]) / step)
	if f >= fr.size():
		match anim:
			"idle":
				f = f % fr.size()
			"death":
				f = fr.size() - 1
				# The dead one lies for a moment and then fades away.
				st["gone"] = float(st["gone"]) + delta
				var spr: Sprite3D = st["sprite"]
				spr.modulate.a = clampf(1.0 - (float(st["gone"]) - 1.2) / 0.8, 0.0, 1.0)
				# The shadow disappears when the figure falls over, and is gone when it has faded.
				var sh: MeshInstance3D = st.get("shadow")
				if sh != null:
					var mat: StandardMaterial3D = (sh.mesh as QuadMesh).material
					mat.albedo_color.a = SHADOW * spr.modulate.a
			"walk_forward", "walk_side":
				# Whole cycles only: frame 0 is close to the idle pose.
				if not _rig_moving and _lag.length() < 0.02 and (st["walk"] as Dictionary).is_empty():
					_play(st, "idle")
					return
				st["t"] = fmod(float(st["t"]), step * fr.size())
				f = int(float(st["t"]) / step) % fr.size()
			_:
				var next := String(st["next"])
				_play(st, "idle" if next == "" else next)
				st["sure"] = next == "attack"
				return
	if bool(st["rev"]):
		f = (fr.size() - f) % fr.size()
	if anim == "death":
		_fall(st, f, fr.size())
	if f != int(st["frame"]):
		st["frame"] = f
		_show(st)


## Death pictures may be wider than the others (384 x 256, same scale and middle), so a long body
## keeps its size. The shadow grows with it. The body falls where the monster stood. If it would end up
## inside a side wall, it gets smaller while it falls, just enough to stay clear of the wall.
func _plan_fall(st: Dictionary) -> void:
	st["fall"] = {}
	var spr: Sprite3D = st["sprite"]
	var rig := get_parent() as Node3D
	var img := _image(frames(String(st["art"]), "death").back())
	if img == null or rig == null or not spr.is_inside_tree():
		return
	var used := img.get_used_rect()
	var px := spr.pixel_size * spr.scale.x
	var mid := img.get_width() / 2.0
	var x := rig.to_local(spr.global_position).x
	var left := x + (used.position.x - mid) * px
	var right := x + (used.end.x - mid) * px
	var room := ROOM_W / 2.0
	var size := 1.0
	if left < -room:
		size = minf(size, (room + x) / (x - left))
	if right > room:
		size = minf(size, (room - x) / (right - x))
	st["fall"] = {"scale": spr.scale.x, "size": clampf(size, MIN_FALL, 1.0),
		"mid": (used.get_center().x - mid) * spr.pixel_size, "width": used.size.x * spr.pixel_size * 1.15}


static func _image(t: Texture2D) -> Image:
	var img := t.get_image() if t != null else null
	if img != null and img.is_compressed():
		img = img.duplicate()
		img.decompress()
	return img


func _fall(st: Dictionary, f: int, n: int) -> void:
	var fall: Dictionary = st.get("fall", {})
	if fall.is_empty() or n < 2:
		return
	var k := smoothstep(0.3, 0.8, float(f) / float(n - 1))
	(st["sprite"] as Sprite3D).scale = Vector3.ONE * float(fall["scale"]) * lerpf(1.0, float(fall["size"]), k)
	var sh: MeshInstance3D = st.get("shadow")
	if sh == null:
		return
	if not fall.has("sx"):
		fall["sx"] = sh.position.x
		fall["sw"] = (sh.mesh as QuadMesh).size.x
	sh.position.x = lerpf(float(fall["sx"]), float(fall["mid"]), k)
	(sh.mesh as QuadMesh).size.x = lerpf(float(fall["sw"]), maxf(float(fall["sw"]), float(fall["width"])), k)


func _show(st: Dictionary) -> void:
	var fr: Array = frames(String(st["art"]), String(st["anim"]))
	if not fr.is_empty():
		(st["sprite"] as Sprite3D).texture = fr[clampi(int(st["frame"]), 0, fr.size() - 1)]


# --- Slash effect ---------------------------------------------------------
## A glowing slash across the figure every time the group loses hits (our own, not in the original).
## Our own animated pictures come first: own_art/fx/slash_<variant>_<frame>.png (for example 4 variants
## with 6 frames each: sword slash, flat slash, claws and a blue magic slash). If none exist,
## two slashes are drawn with code, as before (a single picture that grows and fades).

const SLASH_PX := 192
const SLASH_TIME := 0.32     # seconds in total for the code-drawn slash
const SLASH_FRAME_MS := 55   # ms per frame in the animated slashes
static var _slash_tex: Array = []   # Array of variants; each is an Array[Texture2D] with frames


const SLASH_DIR := "res://own_art/fx"

## Which variants fit which kind of strike (only fits when there are 4 variants).
const SLASH_KIND := {"weapon": [0, 1], "claw": [2], "magic": [3]}


## Returns an Array of variants, each an Array[Texture2D] with the frames in order.
static func slash_textures() -> Array:
	if not _slash_tex.is_empty():
		return _slash_tex
	for v in 8:
		var fr: Array = []
		for i in 16:
			var path := "%s/slash_%d_%d.png" % [SLASH_DIR, v, i]
			if not ResourceLoader.exists(path):
				break
			var t := load(path) as Texture2D
			if t != null:
				fr.append(_black_to_alpha(t))
		if fr.is_empty():
			# Older naming: one picture per variant (slash_0.png …).
			var one := "%s/slash_%d.png" % [SLASH_DIR, v]
			if ResourceLoader.exists(one):
				var t1 := load(one) as Texture2D
				if t1 != null:
					fr.append(_black_to_alpha(t1))
		if not fr.is_empty():
			_slash_tex.append(fr)
	if not _slash_tex.is_empty():
		return _slash_tex
	for v in 2:
		_slash_tex.append([ImageTexture.create_from_image(_slash_image(v))])
	return _slash_tex


## Picks a variant by the kind of strike ("weapon", "claw", "magic"); otherwise random.
static func slash_variant(kind: String) -> int:
	var n := slash_textures().size()
	if n >= 4 and SLASH_KIND.has(kind):
		var opts: Array = SLASH_KIND[kind]
		return int(opts[randi() % opts.size()])
	if n >= 4:
		return [0, 1, 2][randi() % 3]
	return randi() % n


## ChatGPT makes the slash on a black background (transparency gives errors in the picture). If the picture is
## fully opaque, the brightness becomes transparency: black disappears, the glow becomes
## semi-transparent and the core solid, and the colour is pulled up again so it does not get dark.
static func _black_to_alpha(t: Texture2D) -> Texture2D:
	var img := t.get_image()
	if img == null:
		return t
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if img.detect_alpha() != Image.ALPHA_NONE:
		return t
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var a := maxf(c.r, maxf(c.g, c.b))
			if a < 0.04:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			else:
				img.set_pixel(x, y, Color(c.r / a, c.g / a, c.b / a, a))
	return ImageTexture.create_from_image(img)


## The arc runs diagonally from the top right down toward the bottom left. Variant 1 is flatter.
static func _slash_image(variant: int) -> Image:
	var n := SLASH_PX
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n * 0.95, n * 0.95) if variant == 0 else Vector2(n * 1.25, n * 1.1)
	var radius := c.length() * (0.62 if variant == 0 else 0.7)
	var a0 := PI + 0.25
	var a1 := 1.5 * PI - 0.25
	var width := n * (0.1 if variant == 0 else 0.085)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var ang := atan2(d.y, d.x)
			if ang < 0.0:
				ang += TAU
			var t := (ang - a0) / (a1 - a0)
			if t < 0.0 or t > 1.0:
				continue
			# Thickest a little after the middle, pointed at both ends.
			var w := width * pow(sin(PI * t), 0.7) * (0.6 + 0.4 * t)
			var dist := absf(d.length() - radius)
			if w <= 0.01:
				continue
			var core := clampf(1.0 - dist / (w * 0.45), 0.0, 1.0)
			var glow := exp(-pow(dist / (w * 1.6), 2.0))
			var a := clampf(maxf(core, glow * 0.85), 0.0, 1.0)
			if a < 0.01:
				continue
			var col := Color(1.0, 0.55, 0.2).lerp(Color(1.0, 0.97, 0.9), core)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return img


## Every strike that does damage gets its own slash, also killing strikes where the fight ends in
## the same moment. Several strikes in the same round come shortly after each other, so they can be seen one by one.
func _on_hurt(grp: int, kind: String = "") -> void:
	if not Display.slash_fx or not Display.monsters3d or not _groups.has(grp):
		return
	var st: Dictionary = _groups[grp]
	var now := Time.get_ticks_msec() / 1000.0
	var at := maxf(now, float(st.get("slash_at", 0.0)))
	st["slash_at"] = at + 0.12
	if at <= now:
		_slash(st, kind)
	else:
		get_tree().create_timer(at - now, false).timeout.connect(_slash.bind(st, kind))


func _slash(st: Dictionary, kind: String = "") -> void:
	var spr: Sprite3D = st["sprite"]
	if not is_instance_valid(spr):
		return
	var texs := slash_textures()
	var fr: Array = texs[slash_variant(kind)]
	var sl := Sprite3D.new()
	sl.texture = fr[0]
	sl.flip_h = randf() < 0.5
	sl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sl.shaded = false
	sl.no_depth_test = true          # always on top of the figure
	sl.render_priority = 10
	sl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	# About the figure's size, in the middle of the subject (the figure is raised with offset).
	sl.pixel_size = spr.pixel_size * 256.0 / float(sl.texture.get_width()) * 0.8
	sl.position = Vector3(randf_range(-0.08, 0.08), (128 - BASE_PX) * spr.pixel_size + randf_range(-0.05, 0.1), 0.05)
	spr.add_child(sl)
	var tw := sl.create_tween()
	if fr.size() > 1:
		# Animated slash: the frames are shown one after another, and the frames themselves fade at the end.
		for i in range(1, fr.size()):
			tw.tween_interval(SLASH_FRAME_MS / 1000.0)
			tw.tween_callback(_set_tex.bind(sl, fr[i]))
		tw.tween_interval(SLASH_FRAME_MS / 1000.0)
	else:
		sl.scale = Vector3(0.4, 0.4, 1.0)
		tw.tween_property(sl, "scale", Vector3(1.0, 1.0, 1.0), SLASH_TIME * 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sl, "modulate:a", 0.0, SLASH_TIME * 0.75).set_ease(Tween.EASE_IN)
	tw.tween_callback(sl.queue_free)
	# The figure flashes bright briefly when it is hit.
	var base: Color = Color(0.92, 0.86, 0.8)
	spr.modulate = Color(1.6, 1.4, 1.3)
	var tf := spr.create_tween()
	tf.tween_property(spr, "modulate", base, 0.18)


static func _set_tex(sl: Sprite3D, t: Texture2D) -> void:
	if is_instance_valid(sl):
		sl.texture = t

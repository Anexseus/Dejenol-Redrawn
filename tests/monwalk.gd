extends SceneTree
## Monsters with walk pictures walk when the party moves in a fight. Needs no original data.
var M: GDScript   # loaded late: the script needs the autoloads
var fails := 0

class FakeCombat extends Control:
	signal monster_acted(grp: int)
	signal monster_landed(grp: int)
	signal monster_hurt(grp: int, kind: String)
	var monsters: Array = []
	var hostile := true
	var fighting := true
	var held := 0.0
	func hold_round(s: float) -> void:
		held = maxf(held, s)

func _initialize() -> void:
	call_deferred("_run")

func ok(c: bool, what: String) -> void:
	print("OK   " if c else "FAIL ", what)
	if not c:
		fails += 1

func _run() -> void:
	M = load("res://scripts/monster_sprites_3d.gd")
	for ref in [219, 4, 49, 196, 195, 217, 1, 158, 50, 348, 0, 2, 3, 5, 48, 82, 115, 135, 153, 154, 155,
			156, 157, 218, 245, 246, 247, 275, 330, 331, 363, 390,
			6, 7, 8, 9, 10, 11, 12, 51, 52, 63, 83, 102, 116, 117, 159, 160, 161, 162, 197, 198, 220, 221,
			248, 249, 276, 293, 317, 332, 333, 349, 364, 365, 391]:
		var n := []
		for a in M.FULL_ANIMS:
			n.append(M.frames("m%d" % ref, a).size())
		ok(n == [6, 8, 8, 8, 4, 12], "m%d has all frames %s" % [ref, n])
	ok(not M.can_walk("m9999") and M.frame_ms("m9999", "idle") == 180, "monsters without walk pictures are unchanged")
	var world := Node3D.new()
	root.add_child(world)
	var rig := Node3D.new()
	world.add_child(rig)
	var cam := Camera3D.new()
	rig.add_child(cam)
	var cb := FakeCombat.new()
	root.add_child(cb)
	cb.monsters = [{"name": "Skeleton", "ref": 219, "mtype": 9, "msize": 2, "hp": 20, "alive": true, "grp": 0}]
	var m = M.new()
	m.combat = cb
	rig.add_child(m)
	m.set_process(false)
	load("res://scripts/display.gd").monsters3d = true
	var dt := 0.02
	m._process(dt)
	m._process(dt)
	var st: Dictionary = m._groups[0]
	var spr: Sprite3D = st["sprite"]
	ok(st["anim"] == "idle", "stands still at first")
	# [name, move, turn, animation, reverse, mirrored]
	for c in [["forward", Vector3(0, 0, -2), 0.0, "walk_forward", true, false],
			["back", Vector3(0, 0, 2), 0.0, "walk_forward", false, false],
			["turn right", Vector3.ZERO, -PI / 2, "walk_side", false, false],
			["turn left", Vector3.ZERO, PI / 2, "walk_side", false, true]]:
		var seen := {}
		var from := rig.position
		var yaw := rig.rotation.y
		var to: Vector3 = from + rig.transform.basis * (c[1] as Vector3)
		var good := true
		var near := -9.0
		var t := 0.0
		while t < 1.2:
			t += dt
			var k := minf(t / 0.16, 1.0)
			rig.position = from.lerp(to, k)
			rig.rotation.y = yaw + float(c[2]) * k
			m._process(dt)
			near = maxf(near, spr.position.z)
			if String(st["anim"]).begins_with("walk"):
				seen[int(st["frame"])] = true
				good = good and st["anim"] == c[3] and st["rev"] == c[4] and spr.flip_h == c[5]
		ok(good and seen.size() == 8, "%s: right walk, %d of 8 frames" % [c[0], seen.size()])
		ok(st["anim"] == "idle" and not spr.flip_h and is_zero_approx(spr.position.x)
			and is_equal_approx(spr.position.z, -M.STAND), "%s: back in place" % c[0])
		ok(near <= -M.STAND + 0.01, "%s: never closer than its place" % c[0])
	# A teleport is not a walk.
	rig.position += Vector3(10, 0, 0)
	m._process(dt)
	ok(st["anim"] == "idle", "teleport: no walk")
	# An attack interrupts a walk, and a walk does not interrupt an attack.
	rig.position += Vector3(0.2, 0, 0)
	m._process(dt)
	ok(String(st["anim"]).begins_with("walk"), "walks again")
	cb.monster_acted.emit(0)
	rig.position += Vector3(0.2, 0, 0)
	m._process(dt)
	ok(st["anim"] == "attack", "attack is shown while the party moves")
	cb.monster_landed.emit(0)
	cb.monsters[0]["hp"] = 15
	m._process(dt)
	ok(st["anim"] == "attack", "a hit does not interrupt an attack that hits")
	for i in 40:
		m._process(dt)
	ok(st["anim"] == "idle", "idle after the attack")
	cb.monsters[0]["hp"] = 10
	m._process(dt)
	ok(st["anim"] == "hit", "hit")
	for i in 40:
		m._process(dt)
	# Both strike in every round, at every combat speed. A strike that hits is shown whole, after the
	# flinch. One that misses gives way to the flinch.
	cb.monsters[0]["hp"] = 1000
	m._process(dt)
	var Dp = load("res://scripts/display.gd")
	var speed: float = Dp.combat_speed
	for c in [[50, true], [33, true], [25, true], [17, true], [50, false]]:
		Dp.combat_speed = 50.0 / c[0]
		var seen := {}
		var strikes := 0
		var begun := 0
		var was := ""
		var whole := 0
		var last := -1
		for i in 500:
			if i % int(c[0]) == 0:
				strikes += 1
				cb.monster_acted.emit(0)
				if c[1]:
					cb.monster_landed.emit(0)
				cb.monsters[0]["hp"] -= 1
			m._process(dt)
			seen[st["anim"]] = true
			if st["anim"] == "attack" and was != "attack":
				begun += 1
			was = st["anim"]
			var at := int(st["frame"]) if st["anim"] == "attack" else -1
			if last == 7 and at != 7:
				whole += 1
			last = at
		# The last strike may still be under way when the time is up.
		ok(seen.has("hit") and (mini(whole, begun) >= strikes - 1 if c[1] else whole == 0),
			"rounds of %.2f s, %s: flinches, %d whole attacks of %d" % [c[0] * dt, "hits" if c[1] else "misses", whole, strikes])
		for i in 60:
			m._process(dt)
	Dp.combat_speed = speed
	cb.monster_acted.emit(0)
	for i in 5:
		m._process(dt)
	ok(st["anim"] == "attack", "a miss is shown when the party does not hit")
	for i in 60:
		m._process(dt)
	cb.monsters[0]["hp"] = 5
	m._process(dt)
	cb.monsters[0]["alive"] = false
	cb.monsters[0]["hp"] = 0
	for i in 70:
		m._process(dt)
	ok(st["anim"] == "death" and int(st["frame"]) == 11, "death ends on the last frame")
	ok(is_equal_approx(spr.scale.y, spr.scale.x), "the dead skeleton keeps its height")
	# Death pictures of 384 x 256: a body falls where it stood, and gets smaller only by a wall.
	m.clear()
	var wide := []
	for i in 12:
		var im := Image.create(384, 256, false, Image.FORMAT_RGBA8)
		im.fill_rect(Rect2i(8, 200, 368, 48), Color.WHITE)
		wide.append(ImageTexture.create_from_image(im))
	M._frames["m219:death"] = wide
	cb.monsters = []
	for g in 4:
		cb.monsters.append({"name": "Skeleton", "ref": 219, "mtype": 9, "msize": 2, "hp": 20, "alive": true, "grp": g})
	m._process(dt)
	var px: float = m._groups[0]["sprite"].pixel_size * m._groups[0]["sprite"].scale.x
	var stood := {}
	for g in m._groups:
		stood[g] = rig.to_local(m._groups[g]["sprite"].global_position).x
	for c in cb.monsters:
		c["alive"] = false
		c["hp"] = 0
	for i in 70:
		m._process(dt)
	var inside := true
	var still := true
	var sizes := []
	for g in m._groups:
		var sp: Sprite3D = m._groups[g]["sprite"]
		var now: float = sp.pixel_size * sp.scale.x
		var at: float = rig.to_local(sp.global_position).x
		still = still and is_equal_approx(at, stood[g])
		inside = inside and sp.texture.get_width() == 384 and absf(at) + 184.0 * now <= 0.96
		sizes.append(now / px)
	ok(m._groups.size() == 4 and still, "dead bodies stay where the monsters stood")
	ok(inside, "wide bodies stay between the walls")
	ok(sizes[0] < 0.99 and sizes[3] < 0.99 and is_equal_approx(sizes[1], 1.0) and is_equal_approx(sizes[2], 1.0),
		"only the outer bodies get smaller %s" % [sizes])
	_walk_over(world, rig, cb, m)
	print("FAILED %d" % fails if fails else "OK   all")
	quit(1 if fails else 0)

## Peaceful monsters stay where they are when the party turns or steps back. When the fight begins, the
## ones with walk pictures walk to their places in front of the party, and the others are just there.
func _walk_over(world: Node3D, rig: Node3D, cb: FakeCombat, m) -> void:
	var dt := 0.02
	var place := Vector3(0, M.FLOOR_Y, -M.STAND)
	m.open_fn = func(_sq: Vector2i, _dir: int) -> bool: return true
	# [name, ref, turn, step back, animation, mirrored]
	for c in [["monster on the right", 1, PI / 2, 0.0, "walk_side", true],
			["monster on the left", 1, -PI / 2, 0.0, "walk_side", false],
			["monster behind", 1, PI - 0.01, 0.0, "walk_side", true],
			["monster a square ahead", 1, 0.0, 2.0, "walk_forward", false],
			["no walk pictures", 9999, PI / 2, 0.0, "idle", false]]:
		m.clear()
		m._was_on = false
		rig.transform = Transform3D(Basis(), Vector3(1, 0, 1))
		M._frames["m9999:idle"] = M.frames("m1", "idle")
		cb.hostile = false
		cb.fighting = false
		cb.held = 0.0
		cb.monsters = [{"name": "X", "ref": c[1], "mtype": 9, "msize": 1, "hp": 20, "alive": true, "grp": 0}]
		m._process(dt)
		var st: Dictionary = m._groups[0]
		var spr: Sprite3D = st["sprite"]
		var stood := spr.global_position
		for i in 20:
			rig.rotation.y += float(c[2]) / 20.0
			rig.position.z += float(c[3]) / 20.0
			m._process(dt)
		ok(spr.get_parent() == world and spr.global_position.is_equal_approx(stood) and st["anim"] == "idle",
			"%s: a peaceful monster stays" % c[0])
		cb.fighting = true
		m._process(dt)
		var jump := spr.global_position.distance_to(stood)
		if int(c[1]) == 9999:
			ok(spr.position.is_equal_approx(place) and cb.held == 0.0, "%s: there at once, as before" % c[0])
			continue
		var good := true
		var seen := {}
		var t := 0.0
		while t < 4.0 and not (st["walk"] as Dictionary).is_empty():
			var last := spr.position
			m._process(dt)
			t += dt
			jump = maxf(jump, spr.position.distance_to(last))
			if String(st["anim"]).begins_with("walk"):
				seen[int(st["frame"])] = true
				good = good and st["anim"] == c[4] and spr.flip_h == c[5]
		ok(good and seen.size() == 8 and jump < 0.15, "%s: walks over, %.2f s, longest move %.3f m" % [c[0], t, jump])
		ok(t > 0.3 and t < 0.9 and spr.position.is_equal_approx(place) and st["anim"] == "idle" and not spr.flip_h
			and is_equal_approx(spr.modulate.a, 1.0), "%s: arrives and stands still" % c[0])
		ok(cb.held > 0.3, "%s: the round waits (%.2f s)" % [c[0], cb.held])
	_around_a_corner(rig, cb, m)
	m.open_fn = func(_sq: Vector2i, _dir: int) -> bool: return false
	# Four groups: the party turns back while they walk, one attacks on the way, and one dies on the way.
	m.clear()
	m._was_on = false
	rig.transform = Transform3D(Basis(), Vector3(1, 0, 1))
	cb.hostile = false
	cb.fighting = false
	cb.monsters = []
	for g in 4:
		cb.monsters.append({"name": "Kobold", "ref": 1, "mtype": 9, "msize": 1, "hp": 20, "alive": true, "grp": g})
	m._process(dt)
	for i in 20:
		rig.rotation.y += PI / 2 / 20.0
		m._process(dt)
	cb.hostile = true
	m._process(dt)
	var most := 0.0
	var walls := true
	for i in 120:
		var was := {}
		for g in 4:
			was[g] = m._groups[g]["sprite"].global_position
		if i >= 10 and i < 20:
			rig.rotation.y -= PI / 2 / 10.0
		if i == 4:
			cb.monster_acted.emit(0)
			ok(m._groups[0]["anim"] == "attack" and not m._groups[0]["walk"].is_empty(), "attacks on the way")
		if i == 6:
			cb.monsters[3]["alive"] = false
			cb.monsters[3]["hp"] = 0
		m._process(dt)
		for g in 4:
			var at: Vector3 = m._groups[g]["sprite"].global_position
			most = maxf(most, at.distance_to(was[g]))
			walls = walls and absf(at.x - 1.0) < 0.97 and absf(at.z - 1.0) < 0.97
	ok(most < 0.2, "four groups, the party turns on the way: nobody jumps (%.3f m)" % most)
	ok(walls, "nobody walks through a wall")
	ok(m._groups[3]["anim"] == "death" and m._groups[3]["sprite"].get_parent() == world, "one that dies on the way falls there")
	var home := true
	for g in 3:
		home = home and (m._groups[g]["walk"] as Dictionary).is_empty() and m._groups[g]["anim"] == "idle"
	ok(home, "the others arrive")

## A monster two squares away, around a corner: it runs through the open sides and never cuts a wall.
func _around_a_corner(rig: Node3D, cb: FakeCombat, m) -> void:
	# The party is in (0, 0), and the monster in (1, 1). The way goes through (1, 0) only.
	var open := [[Vector2i(0, 0), Vector2i(1, 0)], [Vector2i(1, 0), Vector2i(1, 1)]]
	m.open_fn = func(sq: Vector2i, dir: int) -> bool:
		var to: Vector2i = sq + M.DIRS[dir]
		return open.has([sq, to]) or open.has([to, sq])
	for closed in [false, true]:
		if closed:
			open.clear()
		m.clear()
		m._was_on = false
		rig.transform = Transform3D(Basis(), Vector3(3, 0, 3))
		cb.hostile = false
		cb.fighting = false
		cb.held = 0.0
		# A Giant Owl: wide wings.
		cb.monsters = [{"name": "X", "ref": 154, "mtype": 7, "msize": 2, "hp": 20, "alive": true, "grp": 0}]
		m._process(0.02)
		rig.position = Vector3(1, 0, 1)
		for i in 20:
			m._process(0.02)
		cb.hostile = true
		m._process(0.02)
		var st: Dictionary = m._groups[0]
		var spr: Sprite3D = st["sprite"]
		if closed:
			ok((st["walk"] as Dictionary).is_empty() and is_zero_approx(spr.position.x), "no open way: there at once")
			continue
		var cuts := 0
		var jump := 0.0
		var t := 0.0
		var squares := [m._square(spr.global_position)]
		while t < 3.0 and not (st["walk"] as Dictionary).is_empty():
			var last := spr.global_position
			m._process(0.02)
			t += 0.02
			jump = maxf(jump, spr.global_position.distance_to(last))
			var sq: Vector2i = m._square(spr.global_position)
			if sq != squares[-1]:
				var dir: int = M.DIRS.find(sq - squares[-1])
				if dir < 0 or not m.open_fn.call(squares[-1], dir):
					cuts += 1
				squares.append(sq)
		ok(squares == [Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0)] and cuts == 0, "around a corner: through the open sides %s" % [squares])
		ok(t > 0.4 and t < 1.5 and jump < 0.3 and is_zero_approx(spr.position.x), "around a corner: %.2f s, longest move %.3f m" % [t, jump])
	# Peaceful, with a wall on each side: the wings stay out of the walls while the party turns.
	m.clear()
	m._was_on = false
	rig.transform = Transform3D(Basis(), Vector3(1, 0, 1))
	cb.hostile = false
	m._process(0.02)
	var owl: Sprite3D = m._groups[0]["sprite"]
	var half: float = M.half_px("m154") * owl.pixel_size
	var most := 0.0
	for i in 100:
		if i < 50:
			rig.rotation.y += PI / 2 / 50.0
		if i == 70:
			cb.hostile = true
		m._process(0.02)
		var flat := rig.global_transform.basis.x * half
		for side in [-1.0, 1.0]:
			var tip: Vector3 = owl.global_position + flat * side - Vector3(1, 0, 1)
			most = maxf(most, maxf(absf(tip.x), absf(tip.z)))
	ok(most < 1.0, "a wide monster stays out of the walls (%.3f m)" % most)

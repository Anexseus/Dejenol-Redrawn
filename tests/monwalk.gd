extends SceneTree
## Monsters with walk pictures walk when the party moves in a fight. Needs no original data.
var M: GDScript   # loaded late: the script needs the autoloads
var fails := 0

class FakeCombat extends Control:
	signal monster_acted(grp: int)
	signal monster_hurt(grp: int, kind: String)
	var monsters: Array = []
	var hostile := true
	var fighting := true

func _initialize() -> void:
	call_deferred("_run")

func ok(c: bool, what: String) -> void:
	print("OK   " if c else "FAIL ", what)
	if not c:
		fails += 1

func _run() -> void:
	M = load("res://scripts/monster_sprites_3d.gd")
	for ref in [219, 4, 49, 196, 195, 217, 1, 158, 50, 348]:
		var n := []
		for a in M.FULL_ANIMS:
			n.append(M.frames("m%d" % ref, a).size())
		ok(n == [6, 8, 8, 8, 4, 12], "m%d has all frames %s" % [ref, n])
	ok(not M.can_walk("m245") and M.frame_ms("m245", "idle") == 180, "monsters without walk pictures are unchanged")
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
	cb.monsters[0]["hp"] = 5
	m._process(dt)
	ok(st["anim"] == "hit", "hit")
	cb.monsters[0]["alive"] = false
	cb.monsters[0]["hp"] = 0
	for i in 70:
		m._process(dt)
	ok(st["anim"] == "death" and int(st["frame"]) == 11, "death ends on the last frame")
	ok(is_equal_approx(spr.scale.y, spr.scale.x), "the dead skeleton keeps its height")
	# The dead centipede is pressed down on the floor, but not before it has fallen.
	m.clear()
	cb.monsters = [{"name": "Giant Centipede", "ref": 196, "mtype": 8, "msize": 2, "hp": 20, "alive": true, "grp": 0}]
	m._process(dt)
	cb.monsters[0]["alive"] = false
	cb.monsters[0]["hp"] = 0
	st = m._groups[0]
	spr = st["sprite"]
	var early := true
	for i in 70:
		m._process(dt)
		if int(st["frame"]) < 6:
			early = early and is_equal_approx(spr.scale.y, spr.scale.x)
	ok(early and is_equal_approx(spr.scale.y, spr.scale.x * 0.45), "the dead centipede lies on the floor")
	# Death pictures of 384 x 256: same scale, and a body by the wall slides inside the room.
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
	for c in cb.monsters:
		c["alive"] = false
		c["hp"] = 0
	for i in 70:
		m._process(dt)
	var inside := true
	for g in m._groups:
		var sp: Sprite3D = m._groups[g]["sprite"]
		inside = inside and sp.texture.get_width() == 384 and is_equal_approx(sp.pixel_size * sp.scale.x, px)
		inside = inside and absf(rig.to_local(sp.global_position).x) + 184.0 * px <= 0.96
	ok(m._groups.size() == 4 and inside, "wide bodies keep their size and stay between the walls")
	print("FAILED %d" % fails if fails else "OK   all")
	quit(1 if fails else 0)

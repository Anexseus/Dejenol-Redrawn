extends RefCounted
## Our own dungeon textures (own_art/dungeon/<theme>/...): five themes by depth, several
## wall variants, floor variants, ceiling, door frame and door types. If a theme does not exist, the
## nearest lower theme is used; if none exists, {} is returned and the game uses the old textures.

const DIR := "res://own_art/dungeon"
const THEMES := ["t1_kaelder", "t2_grube", "t3_ruin", "t4_krypt", "t5_dyb"]
## Door type per theme (falling back to wood).
const DOORS := ["door_wood", "door_old", "door_old", "door_iron", "door_rune"]

static var _cache := {}


static func theme_index(depth: int) -> int:
	return clampi((depth - 1) / 3, 0, THEMES.size() - 1)


static func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


## {walls: [Texture2D], floors: [Texture2D], ceil: Texture2D, frame: Texture2D or null,
##  door: Texture2D or null, theme: String}, or {} if turned off / no files.
static func load_set(depth: int) -> Dictionary:
	if not Display.own_dungeon:
		return {}
	var ti := theme_index(depth)
	if _cache.has(ti):
		return _cache[ti]
	var res := {}
	for i in range(ti, -1, -1):
		var base: String = DIR + "/" + THEMES[i] + "/"
		var w0 := _tex(base + "wall_0.png")
		if w0 == null:
			continue
		var walls: Array = [w0]
		for k in range(1, 4):
			var t := _tex(base + "wall_%d.png" % k)
			if t == null:
				break
			walls.append(t)
		var floors: Array = []
		for k in 2:
			var t := _tex(base + "floor_%d.png" % k)
			if t == null:
				break
			floors.append(t)
		res = {"walls": walls, "floors": floors, "ceil": _tex(base + "ceiling_0.png"),
			"frame": _tex(base + "door_frame.png"), "theme": THEMES[i]}
		break
	if not res.is_empty():
		var door := _tex(DIR + "/doors/%s.png" % DOORS[ti])
		if door == null:
			door = _tex(DIR + "/doors/door_wood.png")
		res["door"] = door
	_cache[ti] = res
	return res


static func clear_cache() -> void:
	_cache.clear()


static func _h(a: int, b: int, c: int, d: int) -> int:
	var v := (a * 73856093) ^ (b * 19349663) ^ (c * 83492791) ^ (d * 2654435761)
	v = (v ^ (v >> 13)) * 1274126177
	return absi(v ^ (v >> 16))


## Wall variant for the cell's edge: 0–2 evenly, 3 (detail wall) on about every 10th wall.
static func wall_pick(n: int, depth: int, p: Vector2i, dir: int) -> int:
	if n <= 1:
		return 0
	var h := _h(depth, p.x, p.y, dir + 11)
	if n >= 4 and h % 10 == 0:
		return 3
	return (h / 10) % mini(n, 3)


## Floor variant: mostly variant 0, about every fourth square variant 1.
static func floor_pick(n: int, depth: int, p: Vector2i) -> int:
	if n <= 1:
		return 0
	return 1 if _h(depth, p.x, p.y, 5) % 4 == 0 else 0

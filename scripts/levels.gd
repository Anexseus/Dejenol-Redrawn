class_name Levels
extends RefCounted
## Shared description of a dungeon level, whether it is the game's own
## random maze or one of Mordor's own maps.
##
## Cells are bit fields in the same style as Mordor:
##   1 wall east, 2 wall south, 4 door east, 8 door south, 16 secret door east,
##   32 secret door south, bit 17 rotator, bit 19 rock.

const WALL_E := 1
const WALL_S := 2
const DOOR_E := 4
const DOOR_S := 8
const SECRET_E := 16
const SECRET_S := 32
const STAIRS_UP := 1 << 12
const STAIRS_DOWN := 1 << 13
const TELEPORT := 1 << 14
const SPINNER := 1 << 17
const ROCK := 1 << 19
const CHUTE := 1 << 21
# The rest of the original's square types (the order is in MORDOR.EXE):
const FACE_N := 1 << 6
const FACE_E := 1 << 7
const FACE_S := 1 << 8
const FACE_W := 1 << 9
const EXTINGUISH := 1 << 10
const PIT := 1 << 11
const WATER := 1 << 15
const QUICKSAND := 1 << 16
const ANTI_MAGIC := 1 << 18
const FOG := 1 << 20
const STUD := 1 << 22
## Squares where rescuers look first (Floor.RESCUE).
const RESCUE := 1 << 23

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

enum Edge { OPEN, WALL, DOOR, SECRET }


static func key(p: Vector2i) -> String:
	return "%d,%d" % [p.x, p.y]


## Load level `depth`. maps = DB.MAPS, seed = Game.level_seed(depth).
static func get_level(depth: int, maps: Array, seed_value: int, max_depth: int) -> Dictionary:
	if depth >= 1 and depth <= maps.size():
		return _from_mordor(depth, maps, seed_value, max_depth)
	return _from_generated(depth, seed_value, max_depth)


static func _empty(w: int, h: int) -> Dictionary:
	return {"w": w, "h": h, "cells": [], "areas": [], "lairs": {}, "up": [], "down": [], "chests": [],
		"boss": Vector2i(-1, -1), "tele": {}, "chutes": {}, "mordor": false}


static func _from_generated(depth: int, seed_value: int, max_depth: int) -> Dictionary:
	var g := LevelGen.generate(depth, seed_value, max_depth)
	var grid: Array = g["grid"]
	var n := grid.size()
	var L := _empty(n, n)
	var cells := []
	for y in n:
		for x in n:
			cells.append(ROCK if int(grid[y][x]) == 1 else 0)
	L["cells"] = cells
	L["up"] = [g["up"]]
	if g["down"].x >= 0:
		L["down"] = [g["down"]]
	L["chests"] = g["chests"]
	L["boss"] = g["boss"]
	return L


## Mordor stores the maps with y upward (south at the bottom). We flip them so north is
## up on the map. The wall to the south in a cell becomes the wall to the north, that is
## the south wall in the cell above after the flip.
static func flip_map(m: Dictionary) -> Dictionary:
	var w := int(m["w"])
	var h := int(m["h"])
	var src: Array = m["cells"]
	var src_areas: Array = m.get("areas", [])
	var cells := []
	cells.resize(w * h)
	var areas := []
	areas.resize(w * h)
	var south_bits := WALL_S | DOOR_S | SECRET_S
	for ny in h:
		var oy := h - 1 - ny
		for x in w:
			var v := int(src[oy * w + x]) & ~south_bits
			if oy >= 1:
				v |= int(src[(oy - 1) * w + x]) & south_bits
			cells[ny * w + x] = v
			areas[ny * w + x] = int(src_areas[oy * w + x]) if not src_areas.is_empty() else 0
	var tele := []
	for t in m["tele"]:
		var dy := int(t[3])
		tele.append([int(t[0]), h - 1 - int(t[1]), int(t[2]), (h - 1 - dy) if dy >= 0 else dy, int(t[4])])
	var chutes := []
	for c in m["chutes"]:
		chutes.append([int(c[0]), h - 1 - int(c[1]), int(c[2])])
	return {"w": w, "h": h, "cells": cells, "areas": areas, "lairs": m.get("lairs", {}),
		"masks": m.get("masks", {}), "tele": tele, "chutes": chutes}


static var _flip_cache := {}
static var _flip_source: Array = []


static func _map(maps: Array, depth: int) -> Dictionary:
	if not is_same(_flip_source, maps):
		_flip_cache = {}
		_flip_source = maps
	if not _flip_cache.has(depth):
		_flip_cache[depth] = flip_map(maps[depth - 1])
	return _flip_cache[depth]


static func _from_mordor(depth: int, maps: Array, seed_value: int, max_depth: int) -> Dictionary:
	var m: Dictionary = _map(maps, depth)
	var w := int(m["w"])
	var h := int(m["h"])
	var L := _empty(w, h)
	L["mordor"] = true
	var cells: Array = m["cells"]
	L["cells"] = cells
	L["areas"] = m["areas"]
	L["lairs"] = m["lairs"]
	L["masks"] = m.get("masks", {})
	var up := []
	var down := []
	for i in cells.size():
		var p := Vector2i(i % w, i / w)
		var v := int(cells[i])
		if v & STAIRS_UP:
			up.append(p)
		if v & STAIRS_DOWN:
			down.append(p)
	# Only the map's own stairs up, as in the original (none extra below stairs down).
	L["up"] = up
	L["down"] = down
	for t in m["tele"]:
		L["tele"][key(Vector2i(int(t[0]), int(t[1])))] = [int(t[2]), int(t[3]), int(t[4])]
	for c in m["chutes"]:
		L["chutes"][key(Vector2i(int(c[0]), int(c[1])))] = int(c[2])

	# Chests: a few random (but fixed) places on each level.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var chests := []
	var tries := 0
	while chests.size() < 6 and tries < 400:
		tries += 1
		var p := Vector2i(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1))
		var v := flags(L, p)
		if v & (ROCK | STAIRS_UP | STAIRS_DOWN | TELEPORT | CHUTE | SPINNER):
			continue
		if up.has(p) or chests.has(p):
			continue
		chests.append(p)
	L["chests"] = chests

	if depth >= max_depth:
		var start: Vector2i = up[0] if not up.is_empty() else Vector2i(w / 2, h / 2)
		L["boss"] = farthest(L, start)
	return L


static func _inside(L: Dictionary, p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < int(L["w"]) and p.y < int(L["h"])


## Which room (Mordor "area") the cell belongs to. 0 = corridor without a room.
static func area(L: Dictionary, p: Vector2i) -> int:
	var a: Array = L["areas"]
	if a.is_empty() or not _inside(L, p):
		return 0
	return int(a[p.y * int(L["w"]) + p.x])


static func flags(L: Dictionary, p: Vector2i) -> int:
	if not _inside(L, p):
		return ROCK
	return int(L["cells"][p.y * int(L["w"]) + p.x])


static func _is_rock(L: Dictionary, p: Vector2i) -> bool:
	return (flags(L, p) & ROCK) != 0


static func is_floor(L: Dictionary, p: Vector2i) -> bool:
	return _inside(L, p) and not _is_rock(L, p)


## What is between cell p and the neighbour cell in direction dir (0 N, 1 E, 2 S, 3 W)?
static func edge(L: Dictionary, p: Vector2i, dir: int) -> int:
	var q: Vector2i = p + DIRS[dir]
	if not is_floor(L, q) or not is_floor(L, p):
		return Edge.WALL
	var v := 0
	var east := dir == 1 or dir == 3
	match dir:
		1, 2:
			v = flags(L, p)
		3, 0:
			v = flags(L, q)
	if east:
		if v & WALL_E:
			return Edge.WALL
		if v & SECRET_E:
			return Edge.SECRET
		if v & DOOR_E:
			return Edge.DOOR
	else:
		if v & WALL_S:
			return Edge.WALL
		if v & SECRET_S:
			return Edge.SECRET
		if v & DOOR_S:
			return Edge.DOOR
	return Edge.OPEN


static func can_move(L: Dictionary, p: Vector2i, dir: int) -> bool:
	return edge(L, p, dir) != Edge.WALL


static func farthest(L: Dictionary, start: Vector2i) -> Vector2i:
	var dist := {start: 0}
	var queue := [start]
	var far := start
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		for d in 4:
			if not can_move(L, p, d):
				continue
			var q: Vector2i = p + DIRS[d]
			if dist.has(q):
				continue
			dist[q] = int(dist[p]) + 1
			queue.append(q)
			if int(dist[q]) > int(dist[far]):
				far = q
	return far


static func random_floor(L: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	for i in 500:
		var p := Vector2i(rng.randi_range(0, int(L["w"]) - 1), rng.randi_range(0, int(L["h"]) - 1))
		if is_floor(L, p):
			return p
	return L["up"][0] if not L["up"].is_empty() else Vector2i(0, 0)

class_name LevelGen
extends RefCounted
## Laver et labyrint-niveau ud fra et frø, så samme niveau altid ser ens ud.

const SIZE := 21


static func generate(depth: int, seed_value: int, max_depth: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var g: Array = []
	for y in SIZE:
		var row: Array = []
		row.resize(SIZE)
		row.fill(1)
		g.append(row)

	# 1) Labyrint med "recursive backtracker"
	var dirs := [Vector2i(0, -2), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-2, 0)]
	var stack: Array = [Vector2i(1, 1)]
	g[1][1] = 0
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var options: Array = []
		for d in dirs:
			var n: Vector2i = cur + d
			if n.x > 0 and n.y > 0 and n.x < SIZE - 1 and n.y < SIZE - 1 and g[n.y][n.x] == 1:
				options.append(d)
		if options.is_empty():
			stack.pop_back()
		else:
			var d: Vector2i = options[rng.randi_range(0, options.size() - 1)]
			var nxt: Vector2i = cur + d
			g[cur.y + d.y / 2][cur.x + d.x / 2] = 0
			g[nxt.y][nxt.x] = 0
			stack.append(nxt)

	# 2) Ekstra åbninger, så der opstår løkker
	for i in SIZE * 3:
		var x := rng.randi_range(1, SIZE - 2)
		var y := rng.randi_range(1, SIZE - 2)
		if g[y][x] != 1:
			continue
		var horiz: bool = g[y][x - 1] == 0 and g[y][x + 1] == 0 and g[y - 1][x] == 1 and g[y + 1][x] == 1
		var vert: bool = g[y - 1][x] == 0 and g[y + 1][x] == 0 and g[y][x - 1] == 1 and g[y][x + 1] == 1
		if horiz or vert:
			g[y][x] = 0

	# 3) Et par rum
	for r in 3:
		var w := rng.randi_range(2, 4)
		var h := rng.randi_range(2, 4)
		var rx := rng.randi_range(2, SIZE - 2 - w)
		var ry := rng.randi_range(2, SIZE - 2 - h)
		for yy in range(ry, ry + h):
			for xx in range(rx, rx + w):
				g[yy][xx] = 0

	# 4) Afstande fra starten for at placere trappen ned længst væk
	var start := Vector2i(1, 1)
	var dist := {start: 0}
	var queue: Array = [start]
	var far := start
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var n: Vector2i = p + d
			if g[n.y][n.x] == 0 and not dist.has(n):
				dist[n] = int(dist[p]) + 1
				queue.append(n)
				if int(dist[n]) > int(dist[far]):
					far = n

	# 5) Kister i blindgyder
	var dead_ends: Array = []
	for y in range(1, SIZE - 1):
		for x in range(1, SIZE - 1):
			var p := Vector2i(x, y)
			if g[y][x] != 0 or p == start or p == far:
				continue
			var walls := 0
			for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				if g[y + d.y][x + d.x] == 1:
					walls += 1
			if walls == 3 and int(dist.get(p, 0)) > 4:
				dead_ends.append(p)
	for i in range(dead_ends.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = dead_ends[i]
		dead_ends[i] = dead_ends[j]
		dead_ends[j] = tmp
	var chests: Array = dead_ends.slice(0, mini(4, dead_ends.size()))

	var down := far
	var boss := Vector2i(-1, -1)
	if depth >= max_depth:
		boss = far
		down = Vector2i(-1, -1)

	return {"grid": g, "up": start, "down": down, "boss": boss, "chests": chests}

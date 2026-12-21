class_name Tex
extends RefCounted
## Textures drawn pixel by pixel in code, no picture files.

const S := 64


static func _img() -> Image:
	return Image.create_empty(S, S, false, Image.FORMAT_RGBA8)


static func _noise(rng: RandomNumberGenerator, amount: float) -> float:
	return rng.randf_range(-amount, amount)


static func wall(depth: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + depth
	var tints := [Color(0.55, 0.42, 0.32), Color(0.42, 0.42, 0.46), Color(0.38, 0.45, 0.36),
		Color(0.45, 0.3, 0.3)]
	var base: Color = tints[(depth - 1) % tints.size()]
	var img := _img()
	var brick_h := 16
	var brick_w := 32
	var shades := {}
	for y in S:
		var row := y / brick_h
		var offset := (brick_w / 2) * (row % 2)
		for x in S:
			var bx := ((x + offset) % S) / brick_w
			var key := row * 10 + bx
			if not shades.has(key):
				shades[key] = rng.randf_range(-0.08, 0.08)
			var lx := (x + offset) % brick_w
			var ly := y % brick_h
			var c: Color
			if lx == 0 or ly == 0:
				c = base.darkened(0.55)
			else:
				var v: float = shades[key] + _noise(rng, 0.04)
				c = Color(base.r + v, base.g + v, base.b + v)
				if ly == 1 or lx == 1:
					c = c.lightened(0.12)
				elif ly == brick_h - 1:
					c = c.darkened(0.15)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func floor_tex(depth: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 200 + depth
	var base := Color(0.3, 0.27, 0.24)
	var img := _img()
	for y in S:
		for x in S:
			var tile_edge := (x % 32 == 0) or (y % 32 == 0)
			var c: Color
			if tile_edge:
				c = base.darkened(0.5)
			else:
				var v := _noise(rng, 0.05)
				c = Color(base.r + v, base.g + v, base.b + v)
			img.set_pixel(x, y, c)
	# a few cracks
	for i in 6:
		var p := Vector2i(rng.randi_range(2, S - 3), rng.randi_range(2, S - 3))
		for j in 8:
			img.set_pixel(clampi(p.x, 0, S - 1), clampi(p.y, 0, S - 1), base.darkened(0.45))
			p += Vector2i(rng.randi_range(-1, 1), rng.randi_range(0, 1))
	return ImageTexture.create_from_image(img)


static func ceiling_tex(depth: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + depth
	var base := Color(0.16, 0.14, 0.13)
	var img := _img()
	for y in S:
		for x in S:
			var v := _noise(rng, 0.04)
			img.set_pixel(x, y, Color(base.r + v, base.g + v, base.b + v))
	return ImageTexture.create_from_image(img)


static func stairs(down: bool) -> ImageTexture:
	var img := _img()
	var steps := 6
	for y in S:
		var step := y * steps / S
		var shade := float(step) / steps
		if down:
			shade = 1.0 - shade
		for x in S:
			var c := Color(0.2, 0.18, 0.16).lerp(Color(0.62, 0.58, 0.5), shade)
			if y % (S / steps) == 0:
				c = c.darkened(0.6)
			if x < 3 or x > S - 4:
				c = Color(0.1, 0.08, 0.07)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func wood() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var img := _img()
	for y in S:
		for x in S:
			var plank := (y % 16 == 0)
			var v := sin(x * 0.4 + y * 0.05) * 0.03 + _noise(rng, 0.03)
			var c := Color(0.45 + v, 0.28 + v, 0.14 + v)
			if plank:
				c = c.darkened(0.5)
			if x < 4 or x > S - 5:
				c = Color(0.55, 0.5, 0.35)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func door() -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var img := _img()
	for y in S:
		for x in S:
			var frame := x < 6 or x > S - 7 or y < 5
			var c: Color
			if frame:
				c = Color(0.35, 0.33, 0.3).darkened(rng.randf_range(0.0, 0.15))
			else:
				var plank := (x - 6) % 13 == 0
				var v := _noise(rng, 0.03)
				c = Color(0.42 + v, 0.26 + v, 0.13 + v)
				if plank:
					c = c.darkened(0.45)
				if y == 18 or y == 46:
					c = Color(0.2, 0.2, 0.22)
				if x > 46 and x < 51 and y > 30 and y < 35:
					c = Color(0.8, 0.65, 0.25)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)



static func _hash(a: int, b: int) -> float:
	var h := (a * 73856093) ^ (b * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return float(h & 0xffff) / 65535.0


## The stone wall around a door: the wall's own picture with an arched hole and a ring of voussoirs.
## hw = the opening's half width, spring = the height where the arch starts (world units).
static func door_frame(wall: Image, hw: float, spring: float, cell: float, wall_h: float) -> ImageTexture:
	var N := 128
	var base: Image = wall.duplicate()
	base.convert(Image.FORMAT_RGBA8)
	base.resize(N, N, Image.INTERPOLATE_NEAREST)
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var ring := 0.17
	for py in N:
		for px in N:
			var sx := ((px + 0.5) / N - 0.5) * cell
			var y := wall_h * (1.0 - (py + 0.5) / N)
			var r := 0.0
			var arch := y > spring
			if arch:
				r = Vector2(sx, y - spring).length() - hw
			else:
				r = absf(sx) - hw
			if r < 0.0:
				img.set_pixel(px, py, Color(0, 0, 0, 0))
				continue
			var c := base.get_pixel(px, py)
			if r < ring:
				# Voussoirs: the arch is split into 9 stones, the sides into blocks of 0.3.
				var block := 0
				var edge := false
				if arch:
					var ang := atan2(y - spring, sx)
					var f := ang / (PI / 9.0)
					block = int(floorf(f)) + 100
					edge = absf(f - roundf(f)) < 0.07
				else:
					var f2 := y / 0.3
					block = int(floorf(f2)) * (1 if sx > 0 else -1)
					edge = absf(f2 - roundf(f2)) < 0.06
				var shade := 0.42 + _hash(block, 7) * 0.16 + rng.randf_range(-0.025, 0.025)
				c = Color(shade * 1.08, shade, shade * 0.9)
				if edge or r > ring - 0.018:
					c = c.darkened(0.55)
				elif r < 0.02:
					c = c.lightened(0.15)
			elif r < ring + 0.05:
				c = c.darkened(0.35 * (1.0 - (r - ring) / 0.05))
			c.a = 1.0
			img.set_pixel(px, py, c)
	return ImageTexture.create_from_image(img)


## The wooden door: vertical planks, two iron bands with rivets, a ring as handle and iron fittings along the arch.
static func door_leaf(hw: float, spring: float, pad: float) -> ImageTexture:
	var N := 128
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var lw := hw + pad
	var lh := spring + hw + pad
	var planks := 5
	var plank_shade := []
	for i in planks:
		plank_shade.append(rng.randf_range(-0.05, 0.05))
	for py in N:
		for px in N:
			var sx := ((px + 0.5) / N * 2.0 - 1.0) * lw
			var y := lh * (1.0 - (py + 0.5) / N)
			var inside := absf(sx) <= lw if y <= spring else Vector2(sx, y - spring).length() <= lw
			if not inside:
				img.set_pixel(px, py, Color(0, 0, 0, 0))
				continue
			var rim := (lw - absf(sx)) if y <= spring else (lw - Vector2(sx, y - spring).length())
			var pf := (sx + lw) / (2.0 * lw) * planks
			var pi := clampi(int(pf), 0, planks - 1)
			var grain := sin(y * 23.0 + pi * 2.1) * 0.025 + sin(y * 61.0 + pi) * 0.015 + rng.randf_range(-0.02, 0.02)
			var v: float = plank_shade[pi] + grain
			var c := Color(0.42 + v, 0.27 + v * 0.8, 0.15 + v * 0.5)
			if absf(pf - roundf(pf)) < 0.06:
				c = c.darkened(0.5)
			# Iron bands and fittings along the edge.
			var iron := Color(0.16, 0.16, 0.17)
			for by in [0.32, spring - 0.05]:
				if absf(y - by) < 0.05:
					c = iron.lightened(0.08 if absf(y - by) < 0.02 else 0.0)
					if absf(pf - floorf(pf) - 0.5) < 0.09 and absf(y - by) < 0.025:
						c = Color(0.45, 0.43, 0.4)
			if rim < 0.05:
				c = iron
				if rim < 0.012:
					c = c.darkened(0.5)
			# The ring as handle.
			var dr := Vector2(sx - lw * 0.55, y - spring * 0.62).length()
			if absf(dr - 0.07) < 0.016:
				c = Color(0.5, 0.42, 0.25)
			elif Vector2(sx - lw * 0.55, y - spring * 0.62 - 0.07).length() < 0.025:
				c = iron
			c.a = 1.0
			img.set_pixel(px, py, c)
	return ImageTexture.create_from_image(img)


## The stones of the opening: the wall, a little darker.
static func reveal(wall: Image) -> ImageTexture:
	var img: Image = wall.duplicate()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(64, 64, Image.INTERPOLATE_NEAREST)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.3))
	return ImageTexture.create_from_image(img)

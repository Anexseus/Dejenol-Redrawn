extends SceneTree
## The stairs' green light must not leak out into the corners in the squares next to it (8,11,1 East).
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}
	Gm.depth = 1
	var L: Dictionary = Levels.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = Vector2i(7, int(L["h"]) - 11)
	Gm.facing = 3
	Gm.goto("dungeon", {})
	await _wait(15)
	var d = main.current
	for t in 4:
		if "East" in String(d.facing_label.text):
			break
		d._turn(1)
		await _wait(20)
	print("felt: ", d.facing_label.text)
	var img := root.get_texture().get_image()
	var vr: Rect2 = d.sub.get_parent().get_global_rect() if d.sub.get_parent() is Control else Rect2(0, 0, 400, 400)
	img.save_png("/tmp/sg_full.png")
	print("visning: ", vr)
	# green in the picture: pixels where g is clearly larger than r and b
	var vimg: Image = d.sub.get_texture().get_image()
	var green := 0
	for y in vimg.get_height():
		for x in vimg.get_width():
			var c := vimg.get_pixel(x, y)
			if c.g > c.r * 1.25 and c.g > c.b * 1.25 and c.g > 0.12:
				green += 1
	print("grønne pixels: ", green, " af ", vimg.get_width() * vimg.get_height())
	vimg.save_png("/tmp/sg_view.png")
	# the stairs square itself must still glow green
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(20)
	d = main.current
	vimg = d.sub.get_texture().get_image()
	green = 0
	for y in vimg.get_height():
		for x in vimg.get_width():
			var c := vimg.get_pixel(x, y)
			if c.g > c.r * 1.25 and c.g > c.b * 1.25 and c.g > 0.12:
				green += 1
	print("grønne pixels på trappen: ", green)
	vimg.save_png("/tmp/sg_stair.png")
	print("FÆRDIG")
	quit()

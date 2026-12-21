extends SceneTree
## Screenshot: Scavenger + Gredlan Rogue in the 3D combat view.

func _initialize() -> void:
	call_deferred("_run")

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var MI = load("res://scripts/mordor_import.gd")
	var res: Dictionary = MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	Gm.depth = 1
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].begins_with("face="):
		Gm.facing = int(args[0].substr(5))
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	if args.size() > 0 and args[0].begins_with("face="):
		d.yaw = -int(args[0].substr(5)) * PI / 2.0
		d.rig.rotation.y = d.yaw
		await _wait(3)
	var t: Array = Gm.monster_table()
	var groups: Array = []
	for want in OS.get_cmdline_user_args():
		if want.begins_with("face="):
			continue
		for k in t.size():
			if String(t[k]["name"]) == want:
				groups.append(["r:%d" % k, 1])
				print("found ", want, " ref=", t[k].get("ref"), " msize=", t[k].get("msize"))
				break
	var mons: Array = Gm.monsters_from_groups(groups)
	for m in mons:
		m.erase("shown")
		m["fogged"] = false
	mons[0]["engaged"] = false
	d.call("_start_combat", mons, false)
	await _wait(40)
	root.get_texture().get_image().save_png("/tmp/mon2.png")
	quit()

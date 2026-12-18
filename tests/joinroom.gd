extends SceneTree
## En gruppe, der slutter sig til jer, kommer ikke igen, når man går ind i rummet igen.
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
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	Gm.depth = 3
	var Lv = load("res://scripts/levels.gd")
	var L: Dictionary = Lv.get_level(3, DBn.MAPS, Gm.level_seed(3), DBn.MAX_DEPTH)
	Gm.pos = L["up"][0]
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.get_child(main.get_child_count() - 1)
	var masks: Dictionary = L.get("masks", {})
	var ar := ""
	var groups: Array = []
	for t in 400:
		for k in masks.keys():
			Gm.rooms.erase(Gm.room_key(3, int(k)))
			var gs: Array = Gm.room_monsters(3, int(k), 0, -1, int(masks[k]), false)
			if gs.size() >= 2:
				ar = k
				groups = gs.duplicate(true)
				break
		if ar != "":
			break
	var key: String = Gm.room_key(3, int(ar))
	print("room ", key, " ", groups)
	for scenario in ["one", "all", "part"]:
		Gm.rooms.erase(key)
		var gs: Array = Gm.room_monsters(3, int(ar), 0, -1, int(masks[ar]), false)
		a["companions"] = []
		var mons: Array = Gm.monsters_from_groups(gs)
		mons[0]["engaged"] = false
		d.room_key = key
		d._start_combat(mons, false)
		await _wait(3)
		var c = d.combat
		var idx: Array = []
		for i in c.monsters.size():
			if scenario == "all" or int(c.monsters[i]["grp"]) == 0:
				idx.append(i)
		if scenario == "part":
			idx = [0]
		c.join_offer = idx
		print(scenario, " label ", c._join_label())
		print(scenario, " before: ", c.monsters.map(func(m): return [m["name"], m["grp"], m["alive"]]), " visible ", c.visible)
		var m3d = null
		for ch in d.rig.get_children():
			if ch.get_script() == load("res://scripts/monster_sprites_3d.gd"):
				m3d = ch
		await _wait(5)
		print(scenario, " sprites before ", m3d._groups.keys() if m3d else "none")
		c.accept_join()
		await _wait(3)
		print(scenario, " sprites after ", m3d._groups.keys() if m3d else "none", " anims ", m3d._groups.values().map(func(st): return st["anim"]) if m3d else [])
		print(scenario, " after: ", c.monsters.map(func(m): return [m["name"], m["grp"], m["alive"]]), " visible ", c.visible)
		if c.visible:
			c._end("flee")
			await _wait(3)
		var again: Array = Gm.room_monsters(3, int(ar), 0, -1, int(masks[ar]), false)
		print(scenario, ": companions ", a["companions"].size(), " room state ", Gm.rooms[key]["state"], " groups ", Gm.rooms[key]["groups"], " re-enter ", again)
	quit()

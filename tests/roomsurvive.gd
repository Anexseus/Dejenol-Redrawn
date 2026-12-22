extends SceneTree
## Surviving monsters stay in the room when you walk away from the fight.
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
	var key := ""
	var groups: Array = []
	var tries := 0
	while tries < 400:
		tries += 1
		for ar in masks.keys():
			var k: String = Gm.room_key(3, int(ar))
			Gm.rooms.erase(k)
			var gs: Array = Gm.room_monsters(3, int(ar), 0, -1, int(masks[ar]), false)
			var tot := 0
			for g in gs:
				tot += int(g[1])
			if gs.size() >= 2 or (gs.size() == 1 and tot >= 2):
				key = k
				groups = gs.duplicate(true)
				break
		if key != "":
			break
	print("room ", key, " groups ", groups)
	if key == "":
		print("FAIL no room"); quit(1); return
	var mons: Array = Gm.monsters_from_groups(groups)
	d.room_key = key
	d._start_combat(mons, false)
	await _wait(3)
	# Kill the whole first group, or one in the only group.
	var killed := 0
	for m in d.combat.monsters:
		if int(m["grp"]) == 0 and (groups.size() >= 2 or killed == 0):
			m["alive"] = false
			killed += 1
	d.combat._end("flee")
	await _wait(3)
	var after: Array = Gm.rooms[key]["groups"]
	var again: Array = Gm.room_monsters(3, int(key.get_slice(":", 1)), 0, -1, int(masks[key.get_slice(":", 1)]), false)
	print("after flee ", after, " re-enter ", again)
	var tot0 := 0
	var tot1 := 0
	for g in groups: tot0 += int(g[1])
	for g in again: tot1 += int(g[1])
	# All are killed and then you leave: the room counts as cleared.
	var m2: Array = Gm.monsters_from_groups(again)
	d.room_key = key
	d._start_combat(m2, false)
	await _wait(3)
	for m in d.combat.monsters:
		m["alive"] = false
	d.combat._end("flee")
	await _wait(3)
	print("all gone state=", Gm.rooms[key]["state"], " groups=", Gm.rooms[key]["groups"])
	var ok: bool = tot1 == tot0 - killed and String(Gm.rooms[key]["state"]) == "dead"
	print("PASS" if ok else "FAIL")
	quit()

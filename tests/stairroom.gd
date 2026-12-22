extends SceneTree
## Arrival by stairs: if there are monsters in the room by the stairs, they are met right away
## (not only after you have been out of the room and walk in again).

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Lv = load("res://scripts/levels.gd")
	var MI = load("res://scripts/mordor_import.gd")
	DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 5: await process_frame
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]
	Gm.roster = {"Ann": a}
	var L: Dictionary = Lv.get_level(2, DBn.MAPS, Gm.level_seed(2), DBn.MAX_DEPTH)
	var stair := Vector2i(-1, -1)
	for p in L["up"]:
		if Lv.area(L, p) != 0:
			stair = p
			break
	if stair.x < 0:
		print("no stair in a room on level 2")
		print("RESULT FAIL")
		quit()
		return
	var ar: int = Lv.area(L, stair)
	var lair := int(L["lairs"].get(str(ar), 0))
	var mask := int(L.get("masks", {}).get(str(ar), -1))
	var ok := true
	for case in [[true, true], [false, false]]:
		# Fill the room until there are monsters in it.
		for t in 200:
			Gm.rooms.erase(Gm.room_key(2, ar))
			if not Gm.room_monsters(2, ar, lair, -1, mask, false).is_empty():
				break
		Gm.depth = 2
		Gm.pos = stair
		Gm.goto("dungeon", {"keep_log": true, "arrive": true, "enter_room": case[0]})
		for i in 6: await process_frame
		var d = main.get_child(main.get_child_count() - 1)
		var fight: bool = d.get("in_combat")
		print("enter_room=", case[0], " stair=", stair, " area=", ar, " in_combat=", fight)
		if fight != case[1]:
			ok = false
		if fight:
			d.get("combat").call("end_combat") if d.get("combat").has_method("end_combat") else null
	print("RESULT ", "PASS" if ok else "FAIL")
	quit()

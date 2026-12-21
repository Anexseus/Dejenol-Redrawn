extends SceneTree
## Danish names for Mordor's items and monsters: the names change with the language, the
## original name stays in "name_en", and what is saved in a character follows along.
## Runs in CI with a small made-up data set; with the player's own data cache
## (/mnt/user-data/uploads/Mordor/mordor_data.json) every name must have a translation.

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", what)


func fake_data() -> Dictionary:
	return {
		"items": {
			"m1": {"name": "Iron Dagger", "type": "weapon", "slot": "weapon", "mordor": true, "aligns": 2 | 8,
				"price": 10, "level": 5, "rarity": 0},
			"m2": {"name": "Crest of the Warrior", "type": "misc", "slot": "misc", "mordor": true, "aligns": 1,
				"price": 0, "level": 5, "rarity": 0, "itype": 34},
		},
		"spells": {"s0": {"name": "Charm of Opening", "mordor": true, "mclass": 15, "level": 1}},
		"monster_list": [
			{"name": "Werewolf", "mid": 7, "ref": 7, "mtype": 13, "mlevel": 1},
			{"name": "Asmodeus", "mid": 8, "ref": 8, "mtype": 2, "mlevel": 1},
		],
	}


func _initialize() -> void:
	var db = root.get_node("DB")
	var game = root.get_node("Game")
	var sprites = load("res://scripts/monster_sprites_3d.gd")
	var sheets = load("res://scripts/sheets.gd")
	var path := "/mnt/user-data/uploads/Mordor/mordor_data.json"
	var real := FileAccess.file_exists(path)
	var data: Dictionary = fake_data()
	if real:
		data = JSON.parse_string(FileAccess.get_file_as_string(path))

	Lang.set_language("da")
	db.apply_mordor(data.duplicate(true))
	if real:
		var missing := []
		for id in db.ITEMS:
			var it: Dictionary = db.ITEMS[id]
			if it.has("name_en") and String(it["name"]) == String(it["name_en"]) \
					and not DaNames.ITEMS.has(String(it["name_en"]).split(" (")[0]):
				missing.append(it["name_en"])
		for sid in db.SPELLS:
			if db.SPELLS[sid].has("name_en") and not DaNames.SPELLS.has(String(db.SPELLS[sid]["name_en"])):
				missing.append(db.SPELLS[sid]["name_en"])
		for m in db.MONSTER_LIST:
			if not DaNames.MONSTERS.has(String(m.get("name_en", ""))):
				missing.append(m.get("name_en", m["name"]))
		check(missing.is_empty(), "names without Danish: %s" % [missing])
		print("checked %d items and %d monsters" % [db.ITEMS.size(), db.MONSTER_LIST.size()])
	else:
		check(String(db.ITEMS["m1"]["name"]) == "Jerndolk", "item in Danish: %s" % db.ITEMS["m1"]["name"])
		check(String(db.ITEMS["m1"]["name_en"]) == "Iron Dagger", "name_en kept")
		check(String(db.ITEMS["m1@g"]["name"]) == "Jerndolk (g)", "variant in Danish: %s" % db.ITEMS["m1@g"]["name"])
		check(String(db.ITEMS["m2"]["name"]) == "Krigerens gildemærke", "crest in Danish")
	var opening := ""
	for sid in db.SPELLS:
		if String(db.SPELLS[sid].get("name_en", "")) == "Charm of Opening":
			opening = String(db.SPELLS[sid]["name"])
	check(opening == "Åbningsformular", "spell in Danish: %s" % opening)
	check(sheets.resist_name(0) == "Ild" and sheets.school_name(9) == "Helbredelse", "resistances and schools in Danish")
	var wolf: Dictionary = {}
	for m in db.MONSTER_LIST:
		if String(m.get("name_en", "")) == "Werewolf":
			wolf = m
	var wid := int(wolf.get("mid", -1))
	check(not wolf.is_empty(), "werewolf found")
	check(String(wolf["name"]) == "Varulv", "monster in Danish: %s" % wolf["name"])
	check(game.monster_plural("Kæmpeedderkop") == "Kæmpeedderkopper", "Danish plural: %s" % game.monster_plural("Kæmpeedderkop"))
	check(game.monster_plural("Sortbjørn") == "Sortbjørne", "Danish plural of Sortbjørn")
	check(game.monster_plural("Kæmpeugle") == "Kæmpeugler", "Danish plural of Kæmpeugle")
	check(game.monster_plural("Asmodeus") == "Asmodeus", "a kept name gets no English s in Danish")
	check(sprites.type_fits(wolf), "the werewolf figure still fits the Danish werewolf")

	# A character with a quest and a companion from English data gets Danish names.
	var c := {"name": "Test", "quest": {"type": "monster", "name": "Werewolf", "id": str(wid), "guild": "warrior"},
		"companions": [{"name": "Werewolf", "mid": wid, "hp": 5}]}
	game.refresh_names(c)
	check(String(c["quest"]["name"]) == "Varulv", "quest name follows: %s" % c["quest"]["name"])
	check(String(c["companions"][0]["name"]) == "Varulv", "companion name follows")
	# The quest is credited by id, also when the names differ.
	game.party = [c]
	c["quest"]["name"] = "Werewolf"
	var msgs: Array = game.quest_kill(wolf)
	check(msgs.size() == 1 and c["quest"].is_empty(), "quest credited by id")

	# Back to English: the names are English again.
	Lang.set_language("en")
	db.apply_mordor(data.duplicate(true))
	check(String(db.MONSTER_BY_ID[wid]["name"]) == "Werewolf", "monster in English again")
	if not real:
		check(String(db.ITEMS["m1"]["name"]) == "Iron Dagger", "item in English again")
	check(sheets.resist_name(0) == "Fire", "resistances in English again")
	check(game.monster_plural("Giant Owl") == "Giant Owls", "English plural")
	game.party = []
	print("OK danske_navne" if fails == 0 else "FAIL danske_navne (%d)" % fails)
	quit(1 if fails else 0)

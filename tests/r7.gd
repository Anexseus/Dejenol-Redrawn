extends SceneTree
## Runde 8-9: salgspris med ladninger, Make Level, alder, realign, stat-pulje, trapper op,
## genopfyldning, redning, tåge og perception fremad.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	Gm.rng.seed = 7
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var race: String = DBn.RACES.keys()[0]
	var a: Dictionary = Gm.create_character("Ann", race, Gm.start_guild(), stats)
	var b: Dictionary = Gm.create_character("Bob", race, Gm.start_guild(), stats)
	Gm.party = [a]; Gm.roster = {"Ann": a, "Bob": b}
	# 1. salgspris med ladninger
	var pot := ""
	for id in DBn.ITEMS:
		if DBn.ITEMS[id].get("mordor", false) and Gm.sold_by_charge(id) and int(DBn.ITEMS[id]["charges"]) >= 3 and not String(id).contains("@"):
			pot = id
			break
	var full: int = Gm.full_charges(pot)
	print("drik: ", DBn.ITEMS[pot]["name"], " fulde ", full)
	print("pris fuld ", Gm.store_sell_price(pot, 3, full), " halv ", Gm.store_sell_price(pot, 3, full / 2),
		" dobbelt ", Gm.store_sell_price(pot, 3, full * 2), " tom ", Gm.store_sell_price(pot, 3, 0))
	# 2. Make Level: for lidt guld beholder quest-tingen
	a["quest"] = {"type": "item", "id": pot}
	a["bag"] = [pot]
	a["gold"] = 0; a["bank_gold"] = 0
	a["xp"] = 10000000
	var t: String = Gm.train(a)
	print("train uden guld: ", t, " | taske: ", a["bag"].size(), " quest: ", not a["quest"].is_empty())
	a["gold"] = 100000000
	t = Gm.train(a)
	print("train med guld: ", t.left(40), " | taske: ", a["bag"].size(), " quest: ", not a["quest"].is_empty())
	# 3. alder: 365 dage = 1 år
	var age0 := int(a["age"])
	a["weeks"] = 0; a["days"] = 0
	Gm._age_days(a, 364)
	print("364 dage: år +", int(a["age"]) - age0, " uger ", a["weeks"], " dage ", a["days"])
	Gm._age_days(a, 1)
	print("365 dage: år +", int(a["age"]) - age0, " uger ", a["weeks"], " dage ", a["days"], " i dage ", Gm.age_in_days(a) - age0 * 365)
	# 4. realign fra Unaligned
	var multi := ""
	for id in DBn.ITEMS:
		var it: Dictionary = DBn.ITEMS[id]
		if it.get("mordor", false) and not String(id).contains("@") and int(it.get("aligns", 1)) & 8 and int(it.get("price", 0)) > 0:
			multi = id
			break
	print("realign u->e: ", multi, " ", Gm.can_realign(multi, "e"), " pris ", Gm.realign_cost(multi, "e"), " (0,72x2=", roundi(0.72 * float(DBn.ITEMS[multi]["price"]) * 2), ")",
		" u->g pris ", Gm.realign_cost(multi, "g"))
	# 5. stat-pulje
	for r in DBn.RACE_ORDER:
		var lim: Dictionary = Gm.race_limits(r)
		var base := {}
		var capped := 0
		for k in DBn.STATS:
			base[k] = mini(int(lim["min"][k]) + 5, int(lim["max"][k]))
			if int(lim["max"][k]) < int(lim["min"][k]) + 5:
				capped += 1
		print("pulje ", r, ": bonus ", lim["points"], " pulje ", Gm.creation_pool(lim, base), " (stats under +5: ", capped, ")")
	# 6. trapper op kun fra kortet
	for d in [1, 2, 5]:
		var L := Levels.get_level(d, DBn.MAPS, Gm.level_seed(d), DBn.MAX_DEPTH)
		var real := 0
		for i in (L["cells"] as Array).size():
			if int(L["cells"][i]) & Levels.STAIRS_UP:
				real += 1
		print("niveau ", d, ": trapper op ", (L["up"] as Array).size(), " i kortet ", real)
	# 7. genopfyldning: tælling
	print("rum i niveau 3: ", Gm.header_areas(3), " tælling ", Gm.room_tally_of(3))
	Gm.rooms["3:5"] = {"state": "alive", "groups": []}
	Gm.room_cleared("3:5")
	Gm.rooms["3:6"] = {"state": "alive", "groups": []}
	Gm.room_cleared("3:6")
	print("efter 2 vundne: ", Gm.room_tally_of(3))
	# 8. redning: kun den navngivne
	b["alive"] = false
	b["loc"] = [2, 5, 5, 0]
	var L2 := Levels.get_level(2, DBn.MAPS, Gm.level_seed(2), DBn.MAX_DEPTH)
	var ty := int(L2["h"]) - 5
	a["gold"] = 100000000
	print("forkert sted: ", Gm.hire_rescuers("Bob", 20, ty, 2, a))
	print("rigtigt sted: ", Gm.hire_rescuers("Bob", 6, ty, 2, a), " loc ", b["loc"])
	b["alive"] = true; b["hp"] = 100; b["max_hp"] = 100; b["loc"] = [2, 5, 5, 0]
	print("levende rask: ", Gm.hire_rescuers("Bob", 6, ty, 2, a))
	b["hp"] = 10
	print("levende svag: ", Gm.hire_rescuers("Bob", 6, ty, 2, a), " loc ", b["loc"])
	print("FÆRDIG")
	quit()

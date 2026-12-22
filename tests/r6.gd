extends SceneTree
var logs := []
func _initialize() -> void:
	call_deferred("_run")
func _mon_with(DBn, bit: int) -> Dictionary:
	for m in DBn.MONSTER_LIST:
		if int(m.get("aflags", 0)) & (1 << bit) and int(m.get("glvl", 1)) < 40:
			return m
	return {}
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	Gm.rng.seed = 31
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var race: String = DBn.RACES.keys()[0]
	var a: Dictionary = Gm.create_character("Ann", race, Gm.start_guild(), stats)
	var b: Dictionary = Gm.create_character("Bob", race, Gm.start_guild(), stats)
	for x in [a, b]:
		x["max_hp"] = 50000; x["hp"] = 50000; x["level"] = 30
	Gm.party = [a, b]; Gm.roster = {"Ann": a, "Bob": b}
	var comps := []
	for bit in [3, 5, 8, 6]:
		var m := _mon_with(DBn, bit)
		print("bit ", bit, ": ", m.get("name"), " glvl ", m.get("glvl"))
		var inst: Array = Gm.monsters_from_groups([["n:" + String(m["name"]), 1]])
		var cp: Dictionary = Gm.make_companion(inst[0], 1, 3)
		cp["hp"] = 100000; cp["max_hp"] = 100000
		comps.append(cp)
	a["companions"] = comps
	b["companions"] = [Gm.make_companion(Gm.monsters_from_groups([["n:" + String(_mon_with(DBn, 3)["name"]), 1]])[0], 1, 3)]
	var Combat = load("res://scripts/combat.gd")
	var cb: Control = Combat.new()
	root.add_child(cb)
	cb.log_fn = func(t): logs.append(str(t))
	cb.refresh_fn = func(): pass
	cb.open_fn = func(_c): pass
	var foe := String(DBn.MONSTER_LIST[40]["name"])
	var acc := 0; var kills := 0
	for r in 60:
		var mons: Array = Gm.monsters_from_groups([["n:" + foe, 4], ["n:" + foe, 3]])
		for mm in mons: mm["hp"] = int(mm["hp"]) * 5
		cb.start(mons, false, {})
		cb._companions_turn()
		for mm in cb.monsters:
			if not mm["alive"]: kills += 1
		if not a["alive"] or not b["alive"]:
			print("someone died: ", a["alive"], b["alive"]); a["alive"] = true; b["alive"] = true; a["hp"] = 50000; b["hp"] = 50000
		for cp in a["companions"] + b["companions"]:
			cp["hp"] = maxi(int(cp["hp"]), 1000)
	for l in logs:
		if "accidently" in l: acc += 1
	print("kills ", kills, " accidently lines ", acc, " of ", logs.size())
	var shown := 0
	for l in logs:
		if ("accidently" in l or "Stoned" in l or "breathes" in l or "spits" in l or "electrocutes" in l) and shown < 12:
			print("  ", l); shown += 1
	# Combat Setting = spell
	a["guild"] = "g_mage"; a["guild_levels"] = {"g_mage": 30}
	var sp := ""
	for sid in Gm.spells_for(a):
		if String(DBn.SPELLS[sid]["type"]) in ["dmg_one", "dmg_all"]:
			sp = sid; break
	print("spell for setting: ", sp)
	if sp != "":
		a["default_mode"] = "spell:" + sp
		a["mp"] = 999
		var mons2: Array = Gm.monsters_from_groups([["n:" + foe, 2]])
		cb.start(mons2, false, {})
		cb._apply_defaults()
		print("order: ", cb.orders.get(0, {}))
	# >7 against peaceful ones
	var big := ""
	for sid in DBn.SPELL_ORDER:
		if String(DBn.SPELLS[sid]["type"]) == "dmg_one" and int(DBn.SPELLS[sid]["level"]) > 7:
			big = sid; break
	cb.hostile = false
	logs.clear()
	cb.queue_entry({"m": 0, "kind": "spell", "id": big})
	print("peaced big: ", logs)
	var zero := 0
	for id in DBn.ITEMS:
		if DBn.ITEMS[id].get("mordor", false) and Gm.item_slot(id) == "weapon" and int(DBn.ITEMS[id].get("swings", 1)) == 0:
			zero += 1
	print("weapons with 0 swings: ", zero)
	quit()

extends SceneTree
## Ledsagernes besværgelser og det fælles automap.
var logs := []
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	Gm.rng.seed = 5
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var race: String = DBn.RACES.keys()[0]
	var a: Dictionary = Gm.create_character("Ann", race, Gm.start_guild(), stats)
	var b: Dictionary = Gm.create_character("Bob", race, Gm.start_guild(), stats)
	for x in [a, b]:
		x["max_hp"] = 50000; x["hp"] = 50000; x["level"] = 30
	Gm.party = [a, b]; Gm.roster = {"Ann": a, "Bob": b}
	# en troldmand-agtig ledsager
	var caster: Dictionary = {}
	for m in DBn.MONSTER_LIST:
		if int(m.get("sflags", 0)) > 0 and int(m.get("mtype", -1)) == 15 and int(m.get("glvl", 1)) >= 12 and int(m.get("aflags", 0)) & 0x38 == 0:
			caster = m
			break
	print("caster: ", caster.get("name"), " glvl ", caster.get("glvl"), " sflags ", caster.get("sflags"))
	var inst: Array = Gm.monsters_from_groups([["n:" + String(caster["name"]), 1]])
	var cp: Dictionary = Gm.make_companion(inst[0], 1, 3)
	cp["hp"] = 100000; cp["max_hp"] = 100000
	a["companions"] = [cp]
	var picks := 0
	for i in 200:
		if Gm.choose_monster_spell(cp) != "": picks += 1
	print("cp sflags ", cp.get("sflags"), " found ", cp.get("found"), " found0 ", cp.get("found0"), " picks/200 ", picks)
	var Combat = load("res://scripts/combat.gd")
	var cb: Control = Combat.new()
	root.add_child(cb)
	cb.log_fn = func(t): logs.append(str(t))
	cb.refresh_fn = func(): pass
	cb.open_fn = func(_c): pass
	var foe := String(DBn.MONSTER_LIST[30]["name"])
	for r in 40:
		var mons: Array = Gm.monsters_from_groups([["n:" + foe, 4], ["n:" + foe, 3]])
		for mm in mons: mm["hp"] = int(mm["hp"]) * 3
		cb.start(mons, false, {})
		cb._companions_turn()
		a["alive"] = true; b["alive"] = true; a["hp"] = 50000; b["hp"] = 50000
		cp["hp"] = 100000
	var casts := 0; var fails := 0; var acc := 0; var strikes := 0
	for l in logs:
		if " casts " in l: casts += 1
		if "failed in casting" in l: fails += 1
		if "accidently cast" in l: acc += 1
	print("kast ", casts, " mislykket ", fails, " uheld ", acc, " linjer ", logs.size())
	var shown := 0
	for l in logs:
		if (" casts " in l or "casting" in l or "hits" in l) and shown < 12:
			print("  ", l); shown += 1
	# fælles automap
	Gm.party = []
	Gm.new_world()
	a["explored"] = {"1": {"3,3": true, "4,3": true}}
	b["explored"] = {"1": {"9,9": true}, "2": {"1,1": true}}
	Gm.save_world()
	print("a har eget kort: ", a.has("explored"), " b: ", b.has("explored"))
	print("fælles niveau 1: ", Gm.world_map["1"].keys(), " niveau 2: ", Gm.world_map.get("2", {}).keys())
	Gm.party = [a]
	Gm.share_maps()
	Gm.mark_explored(1, Vector2i(5, 5))
	Gm.party = [b]
	Gm.share_maps()
	print("Bob ser Anns nye felt: ", Gm.explored_for(1).has("5,5"))
	var d := {"seed": 1, "wmap": Gm.world_map}
	Gm._load_world_dict(JSON.parse_string(JSON.stringify(d)))
	print("efter genindlæsning: ", Gm.explored_for(1).has("5,5"), " ", Gm.explored_for(1).size(), " felter")
	print("FÆRDIG")
	quit()

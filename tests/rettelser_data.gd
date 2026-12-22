extends SceneTree
## The fixes from the code review, tested with the original data (so they do not run in CI):
## putting equipment on does not identify it, Combat Setting as a spell, the chest and the squares'
## effect on steps during combat, anti-magic read from the map, cursed quest items, paralysis,
## Uncurse and the copy of the data files. Mordor v1.1's DATA folder must be in
## /mnt/user-data/uploads/Mordor/mordor. The data-free parts are in tests/rettelser.gd.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok: fails += 1

func _mons(DBn, engaged: bool) -> Array:
	var picks := []
	for i in DBn.MONSTER_LIST.size():
		var nm := String(DBn.MONSTER_LIST[i]["name"])
		if nm in ["Orc", "Troll", "Giant Spider"]: picks.append(i)
	var mons := []
	for g in picks.size():
		for k in 2:
			var m0: Dictionary = DBn.MONSTER_LIST[picks[g]].duplicate(true)
			m0["alive"] = true; m0["grp"] = g; m0["hp"] = 20; m0["engaged"] = engaged
			mons.append(m0)
	return mons

func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var guild := ""
	for g in DBn.GUILDS:
		var types := []
		for sid in DBn.GUILDS[g].get("spells", {}):
			if int(DBn.GUILDS[g]["spells"][sid]) <= 20:
				types.append(String(DBn.SPELLS[sid].get("type", "")))
		if types.has("heal_one") and (types.has("dmg_one") or types.has("dmg_all")):
			guild = g; break
	var stats := {"str": 17, "int": 18, "wis": 18, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], guild, stats, "good")
	var b: Dictionary = Gm.create_character("Bo", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	a["level"] = 20; a["mp"] = 999; a["max_mp"] = 999
	for c9 in [a, b]:
		c9["max_hp"] = 900; c9["hp"] = 900
	Gm.party = [a, b]; Gm.roster = {"Ann": a, "Bo": b}; Gm.active = 0
	var spells: Array = Gm.spells_for(a)
	var heal := ""; var dmg := ""
	for sid in spells:
		var t := String(DBn.SPELLS[sid].get("type", ""))
		if t == "heal_one" and heal == "": heal = sid
		if t in ["dmg_one", "dmg_all"] and int(DBn.SPELLS[sid].get("level", 1)) <= 7 and dmg == "": dmg = sid
	print("gilde ", guild, " heal ", heal, " dmg ", dmg)

	# ---------- A: putting on + taking off identifies ----------
	print("--- A: udstyr på og af")
	var wid := ""
	for id in DBn.ITEMS:
		var it: Dictionary = DBn.ITEMS[id]
		if not it.get("mordor", false) or it.get("variant", false): continue
		var sl: String = Gm.item_slot(String(id))
		if sl == "": continue
		if Gm.is_cursed(String(id)) or Gm.align_opposite(a, String(id)): continue
		if Gm.wear_refusal(a, String(id), "misc1" if sl == "misc" else sl) != "": continue
		wid = String(id); break
	print("ting: ", wid, " ", DBn.ITEMS[wid]["name"])
	Gm.add_charges(a, wid, Gm.full_charges(wid), 0)
	a["bag"].append(wid)
	var k0: int = a["bag"].find(wid)
	print("ID-niveau i tasken før: ", Gm.id_level_at(a, k0), "  vises som: ", Gm.label_for_level(wid, Gm.id_level_at(a, k0)))
	_check(Gm.id_level_at(a, k0) == 0, "tingen er uidentificeret til at begynde med")
	print(Gm.equip_item(a, wid))
	var wslot := ""
	for sl2 in DBn.SLOTS:
		if String(a.get(sl2, "")) == wid: wslot = sl2
	print("sidder i: ", wslot)
	print(Gm.unequip_slot(a, wslot))
	var k1: int = a["bag"].find(wid)
	print("ID-niveau i tasken efter: ", Gm.id_level_at(a, k1), "  vises som: ", Gm.label_for_level(wid, Gm.id_level_at(a, k1)))
	_check(Gm.id_level_at(a, k1) == 0, "tingen er stadig uidentificeret efter på + af")
	a["bag"].clear(); a.erase("chg"); a.erase("idl")

	# ---------- F: cursed items as quest items ----------
	print("--- F: quest-ting")
	# The game's own choice of quest item, many times: no cursed item may come out.
	var cursed_seen := []
	var picked := 0
	for i9 in 4000:
		var qid: String = Gm._quest_item(10)
		if qid == "": continue
		picked += 1
		if Gm.is_cursed(qid) and not cursed_seen.has(String(DBn.ITEMS[qid]["name"])):
			cursed_seen.append(String(DBn.ITEMS[qid]["name"]))
	var band := int(10 / 1.5) + 1
	var cursed_in_band := 0
	for id in DBn.ITEMS:
		var it2: Dictionary = DBn.ITEMS[id]
		if it2.get("mordor", false) and not it2.get("variant", false) and int(it2.get("level", 0)) >= 1 \
				and int(it2.get("level", 0)) <= band and int(it2.get("price", 0)) >= 100 and Gm.is_cursed(String(id)):
			cursed_in_band += 1
	print("valg: ", picked, "  forbandede ting i samme niveaubånd: ", cursed_in_band, "  forbandede valgt: ", cursed_seen)
	_check(cursed_in_band > 0, "kontrol: der findes forbandede ting, der ellers kunne vælges")
	_check(picked > 0 and cursed_seen.is_empty(), "ingen forbandede ting kan blive quest-ting")

	# ---------- The dungeon ----------
	Gm.depth = 1
	var L: Dictionary = Levels.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	var w := int(L["w"]); var h := int(L["h"])
	var p0 := Vector2i(-1, -1); var dir0 := -1
	for y in h:
		for x in w:
			var p := Vector2i(x, y)
			var ar: int = Levels.area(L, p)
			if ar <= 0 or Levels.flags(L, p) != 0: continue
			for dd in 4:
				var q: Vector2i = p + Levels.DIRS[dd]
				if Levels.can_move(L, p, dd) and Levels.area(L, q) == ar and Levels.flags(L, q) == 0:
					p0 = p; dir0 = dd; break
			if dir0 >= 0: break
		if dir0 >= 0: break
	var q0: Vector2i = p0 + Levels.DIRS[dir0]
	print("rum: ", p0, " -> ", q0, " område ", Levels.area(L, p0))
	Gm.pos = p0; Gm.facing = dir0
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.current
	print("i kamp ved start: ", d.in_combat, "  cells-type: ", typeof(d.level["cells"]))
	d.current_area = Levels.area(d.level, Gm.pos)

	# ---------- B: Combat Setting = spell ----------
	print("--- B: Combat Setting = besværgelse")
	a["default_mode"] = "spell:" + dmg
	b["default_mode"] = "fight"
	d._start_combat(_mons(DBn, true), false)
	var cb = d.combat
	cb.paused = true
	if cb.timer: cb.timer.stop()
	a["mp"] = 150
	print("gruppen: ", Gm.party.map(func(x): return x["name"]))
	print("fjendtlig start: ", cb.hostile, "  ordrer: ", cb.orders, "  modes: ", cb.modes)
	_check(cb.orders.has(0), "Ann har sin besværgelse som ordre, når kampen begynder fjendtligt")
	var mp0 := int(a["mp"])
	cb._resolve_round(false)
	print("efter en runde: Anns MP ", mp0, " -> ", int(a["mp"]), "  ordrer: ", cb.orders)
	_check(int(a["mp"]) < mp0, "Ann kaster sin besværgelse i første runde")
	# end the fight
	for m in cb.monsters:
		m["alive"] = false; m["hp"] = 0
	cb._end("flee")
	await _wait(5)
	for c0 in [a, b]:
		c0["hp"] = int(c0["max_hp"]); c0["alive"] = true
	a["mp"] = 999
	# Check: peaceful start, then attack
	d.current_area = Levels.area(d.level, Gm.pos)
	d._start_combat(_mons(DBn, false), false)
	cb = d.combat
	cb.paused = true
	if cb.timer: cb.timer.stop()
	print("fredelig start: hostile=", cb.hostile, " ordrer: ", cb.orders)
	cb._provoke()
	print("efter angreb: hostile=", cb.hostile, " ordrer: ", cb.orders, "  gruppen: ", Gm.party.map(func(x): return x["name"]))
	_check(cb.orders.has(0), "kontrol: efter en fredelig start og et angreb står besværgelsen som ordre")
	for m in cb.monsters:
		m["alive"] = false; m["hp"] = 0
	cb._end("flee")
	await _wait(5)
	a["default_mode"] = "fight"
	for c0 in [a, b]:
		c0["hp"] = int(c0["max_hp"]); c0["alive"] = true

	# ---------- C + D: chest and squares when walking in the room during combat ----------
	print("--- C/D: skridt i rummet under kamp")
	var mons: Array = _mons(DBn, true)
	var ch := {}
	for t2 in 2000:
		ch = Gm.roll_container(mons, 0)
		if not ch.is_empty(): break
	print("kiste: ", ch.get("kind", "?"), " guld ", ch.get("gold", "?"), " ting ", ch.get("items", []))
	Gm.place_chest(Gm.depth, Gm.pos, ch)
	# The neighbour square is made anti-magic + pit (like a square in the original's map).
	var qi: int = q0.y * int(d.level["w"]) + q0.x
	d.level["cells"][qi] = int(d.level["cells"][qi]) | Levels.ANTI_MAGIC | Levels.PIT
	print("nabofeltets flag: ", Levels.flags(d.level, q0))
	d.current_area = Levels.area(d.level, Gm.pos)
	d._start_combat(mons, false)
	cb = d.combat
	cb.paused = true
	if cb.timer: cb.timer.stop()
	var hp_before := [int(a["hp"]), int(b["hp"])]
	var turn0 := int(Gm.turn)
	Gm.facing = dir0
	d._step(0)
	for i in 200:
		await process_frame
		if not d.moving: break
	print("står nu på ", Gm.pos, " (kisten blev sat på ", p0, ")  anti_magic=", Gm.anti_magic, " hp ", hp_before, " -> ", [int(a["hp"]), int(b["hp"])], " tur ", turn0, " -> ", int(Gm.turn))
	_check(Gm.pos == q0, "gruppen flyttede sig et felt i rummet under kampen")
	_check(d.in_combat, "kampen går videre efter skridtet")
	_check(int(Gm.turn) == turn0 + 1, "skridtet tæller som en tur")
	_check(Gm.chest_at(Gm.depth, p0).is_empty() and is_same(Gm.chest_at(Gm.depth, q0), ch), "kisten fulgte med gruppen til det nye felt")
	_check(Gm.anti_magic, "anti-magi-feltet virker, når man træder ind på det under kamp")
	_check(int(a["hp"]) < hp_before[0] or int(b["hp"]) < hp_before[1], "gruben skader, når man træder i den under kamp")
	var gold0 := int(a["gold"]) + int(b["gold"])
	for m in cb.monsters:
		m["alive"] = false; m["hp"] = 0
	cb._victory()
	await _wait(5)
	var gold1 := int(a["gold"]) + int(b["gold"])
	var left: Dictionary = Gm.chest_at(Gm.depth, p0)
	print("guld før sejr ", gold0, " efter ", gold1, "  kiste på startfeltet: ", not left.is_empty(), " (guld i kisten ", left.get("gold", 0), ")  kiste her: ", not Gm.chest_at(Gm.depth, Gm.pos).is_empty())
	_check(not (gold1 > gold0 and not left.is_empty()), "gruppen får ikke både guld uden kiste og en kiste, der står tilbage")
	_check(gold1 == gold0 and is_same(Gm.chest_at(Gm.depth, Gm.pos), ch), "sejren giver kisten, hvor gruppen står, og ikke guld ved siden af")
	# Can Ann cast on the anti-magic square right now?
	b["hp"] = 1
	a["mp"] = 150
	print("gruppen: ", Gm.party.map(func(x): return x["name"]))
	var r1: String = Gm.cast_outside({"m": 0, "kind": "spell", "id": heal})
	print("kast på anti-magi-feltet efter kampen: ", r1)
	_check(r1.find("Anti-Magic") >= 0, "besværgelser afvises på anti-magi-feltet efter kampen")

	# ---------- E: the flag sticks ----------
	print("--- E: anti-magi-flaget")
	Gm.remove_chest(Gm.depth, p0)
	for c0 in [a, b]:
		c0["hp"] = int(c0["max_hp"]); c0["alive"] = true
	# An ordinary step back and forward again: now the square must take effect.
	Gm.facing = (dir0 + 2) % 4
	d.current_area = Levels.area(d.level, Gm.pos)
	d._step(0)
	for i in 200:
		await process_frame
		if not d.moving: break
	await _wait(3)
	print("tilbage på ", Gm.pos, " anti_magic=", Gm.anti_magic, " i kamp=", d.in_combat)
	if d.in_combat:
		for m in d.combat.monsters:
			m["alive"] = false; m["hp"] = 0
		d.combat._end("flee")
		await _wait(5)
	Gm.facing = dir0
	var hp2 := [int(a["hp"]), int(b["hp"])]
	d._step(0)
	for i in 200:
		await process_frame
		if not d.moving: break
	await _wait(3)
	print("almindeligt skridt ind på feltet: pos ", Gm.pos, " anti_magic=", Gm.anti_magic, " hp ", hp2, " -> ", [int(a["hp"]), int(b["hp"])], " i kamp=", d.in_combat)
	_check(Gm.anti_magic, "kontrol: et almindeligt skridt ind på feltet slår anti-magi til")
	if d.in_combat:
		for m in d.combat.monsters:
			m["alive"] = false; m["hp"] = 0
		d.combat._end("flee")
		await _wait(5)
	# Back to town (as after a party death or Exit to menu on the square).
	for c0 in [a, b]:
		c0["hp"] = int(c0["max_hp"]); c0["alive"] = true
	Gm.depth = 0
	Gm.goto("town", {})
	await _wait(10)
	b["hp"] = 1
	a["mp"] = 150
	var r2: String = Gm.cast_outside({"m": 0, "kind": "spell", "id": heal})
	print("i byen: anti_magic=", Gm.anti_magic, "  kast af helbredelse: ", r2)
	_check(not Gm.anti_magic, "anti-magi er slået fra, når gruppen står i byen")

	# ---------- G: a paralyzed character cannot touch their items ----------
	print("--- G: lammelse")
	var town = main.current
	for c0 in [a, b]:
		c0["hp"] = int(c0["max_hp"]); c0["alive"] = true
	for sl3 in DBn.SLOTS:
		a[sl3] = ""
	a["bag"] = []
	for key3 in ["chg", "idl", "eqch", "eqidl", "cursed"]:
		a.erase(key3)
	Gm.add_charges(a, wid, Gm.full_charges(wid), 0)
	a["bag"].append(wid)
	Gm.active = 0
	town.sheets._set_otab("items")
	town.sheets.refresh()
	await _wait(3)
	var row := -1
	for i8 in town.sheets.item_rows.size():
		if String(town.sheets.item_rows[i8].get("kind", "")) == "bag" and String(town.sheets.item_rows[i8].get("id", "")) == wid:
			row = i8
	_check(row >= 0, "dolken står i listen")
	_check(town.sheets.item_list.get_item_text(row).find(String(DBn.ITEMS[wid]["name"])) < 0, "listen røber ikke navnet på den uidentificerede dolk (%s)" % town.sheets.item_list.get_item_text(row))
	town.sheets.item_list.select(row)
	a["ail"] = {"para": 5}
	town.sheets._item_equip()
	_check(a["bag"].has(wid) and String(a.get(wslot, "")) != wid, "en lammet karakter kan ikke tage udstyr på")
	a["ail"] = {}
	town.sheets.item_list.select(row)
	town.sheets._item_equip()
	await _wait(3)
	_check(String(a.get(wslot, "")) == wid, "kontrol: uden lammelse tages dolken på")
	var worn_row := -1
	for i8 in town.sheets.item_rows.size():
		if String(town.sheets.item_rows[i8].get("kind", "")) == "slot" and String(town.sheets.item_rows[i8].get("id", "")) == wid:
			worn_row = i8
	_check(worn_row >= 0 and town.sheets.item_list.get_item_text(worn_row).find(String(DBn.ITEMS[wid]["name"])) < 0,
		"også på kroppen vises dolken som uidentificeret")

	# ---------- H: Uncurse gives the item back with its charges, fully identified ----------
	print("--- H: Uncurse")
	var cid := ""
	for id in DBn.ITEMS:
		var it3: Dictionary = DBn.ITEMS[id]
		if it3.get("mordor", false) and not it3.get("variant", false) and Gm.full_charges(String(id)) > 1 \
				and Gm.item_slot(String(id)) != "":
			cid = String(id); break
	var cslot: String = Gm.item_slot(cid)
	if cslot == "misc": cslot = "misc1"
	print("ting: ", cid, " ", DBn.ITEMS[cid]["name"], " (", Gm.full_charges(cid), " ladninger) i ", cslot)
	a[cslot] = cid
	a["cursed"] = {cslot: true}
	a["eqch"] = {cslot: 1}
	a["eqidl"] = {cslot: 0}
	a["gold"] = 50000000
	Gm.goto("shop", {})
	await _wait(10)
	var shop = main.current._popup
	shop._refresh()
	shop.cursed_opt.select(shop.cursed_rows.find(cslot))
	shop._uncurse()
	var ck: int = a["bag"].find(cid)
	_check(String(a.get(cslot, "")) == "" and ck >= 0, "tingen er taget af og ligger i tasken")
	_check(Gm.charges_at(a, ck) == 1, "den har stadig sin ene ladning (%d)" % Gm.charges_at(a, ck))
	_check(Gm.id_level_at(a, ck) == 3, "og er fuldt identificeret")

	# ---------- I: the copy of the data files in the user folder ----------
	print("--- I: kopi af datafilerne")
	MordorImport.keep_copy("/mnt/user-data/uploads/Mordor/mordor")
	var kept := 0
	for fname in MordorImport.DATA_FILES:
		if FileAccess.file_exists(MordorImport.KEEP_DIR.path_join("DATA").path_join(fname)): kept += 1
	_check(kept == MordorImport.DATA_FILES.size(), "de fem datafiler er kopieret til brugermappen (%d)" % kept)
	var cache_g := ProjectSettings.globalize_path(MordorImport.CACHE_PATH)
	var had_cache := FileAccess.file_exists(MordorImport.CACHE_PATH)
	if had_cache: DirAccess.rename_absolute(cache_g, cache_g + ".stash")
	var cf := FileAccess.open(MordorImport.CACHE_PATH, FileAccess.WRITE)
	cf.store_string(JSON.stringify({"version": 1, "source": "/findes/ikke"}))
	cf.close()
	var again: Dictionary = MordorImport.load_cache()
	_check(not again.is_empty(), "en forældet cache læses igen fra kopien, når den oprindelige mappe er væk")
	_check(String(again.get("source", "")) == "/findes/ikke", "kilden står stadig som den oprindelige mappe (%s)" % String(again.get("source", "")))
	DirAccess.remove_absolute(cache_g)
	if had_cache: DirAccess.rename_absolute(cache_g + ".stash", cache_g)
	print("FEJL: %d" % fails)
	quit(1 if fails else 0)

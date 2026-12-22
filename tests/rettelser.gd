extends SceneTree
## The fixes from the code review, tested without the original data (runs in CI): identification
## and charges follow the individual copy, destruction also hits worn equipment, the tavern's
## bounty, Total Exp., anti-magic read from the map, and the fixes of the original's bugs, which each
## only work when the setting under "Original Bugs" is turned on.
## The items are written by hand (marked as Mordor items, so they can be unidentified).
var fails := 0
const FILES := ["user://characters.json", "user://characters.json.bak", "user://dybet_world.json",
	"user://dybet_world.json.bak", "user://dybet_world_egne.json", "user://dybet_world_egne.json.bak"]
const FAKE := ["m9001", "m9002", "m9003", "m9004", "m9005"]
func _initialize() -> void:
	call_deferred("_run")
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
## Move the real saved games out of the way while the test runs, and put them back afterwards.
func _stash() -> void:
	for f in FILES:
		var g := ProjectSettings.globalize_path(f)
		DirAccess.remove_absolute(g + ".stash")
		if FileAccess.file_exists(f):
			DirAccess.rename_absolute(g, g + ".stash")
func _unstash() -> void:
	for f in FILES:
		var g := ProjectSettings.globalize_path(f)
		DirAccess.remove_absolute(g)
		if FileAccess.file_exists(f + ".stash"):
			DirAccess.rename_absolute(g + ".stash", g)
func _put(G, c: Dictionary, id: String, charges: int, idl: int) -> int:
	G.add_charges(c, id, charges, idl)
	c["bag"].append(id)
	return c["bag"].size() - 1
func _empty(c: Dictionary) -> void:
	c["bag"] = []
	for k in ["chg", "idl", "eqch", "eqidl", "cursed"]:
		c.erase(k)
	for s in DB.SLOTS:
		c[s] = ""
func _run() -> void:
	var G = root.get_node("Game")
	var DBn = root.get_node("DB")
	var D = load("res://scripts/display.gd")
	var T = load("res://scripts/tavern.gd")
	D.load_settings()
	var was := {}
	for f in D.BUG_FIXES:
		was[String(f[0])] = D.bug_fix(String(f[0]))
	_stash()
	DBn.use_base()
	G.load_roster()
	G.known_items = {}
	DBn.ITEMS["m9001"] = {"name": "Test Blade", "type": "weapon", "kind": "Våben", "slot": "weapon", "mordor": true,
		"itype": 3, "guilds": [], "use": 0, "req": {}, "mods": {}, "level": 1, "price": 500, "hands": 1}
	DBn.ITEMS["m9002"] = {"name": "Test Rod", "type": "misc", "kind": "Ting", "mordor": true, "itype": 28,
		"guilds": [], "use": 0, "req": {}, "mods": {}, "charges": 5, "level": 1, "price": 500}
	DBn.ITEMS["m9003"] = {"name": "Test Ring", "type": "misc", "kind": "Ting", "slot": "ring", "mordor": true,
		"itype": 21, "guilds": [], "use": 0, "req": {}, "mods": {}, "charges": 4, "level": 1, "price": 500}
	DBn.ITEMS["m9004"] = {"name": "Test Bane", "type": "armor", "kind": "Rustning", "slot": "armor", "mordor": true,
		"itype": 9, "guilds": [], "use": 0, "req": {}, "mods": {}, "level": 1, "price": 500,
		"cursed_flag": true, "cursed_type": 1}
	DBn.ITEMS["m9005"] = {"name": "Test Crest", "type": "misc", "kind": "Ting", "mordor": true, "itype": 34,
		"guilds": [], "use": 0, "req": {}, "mods": {}, "level": 1, "price": 500, "special": 500}
	var stats := {"str": 15, "int": 12, "wis": 12, "con": 14, "cha": 10, "dex": 17}
	var c: Dictionary = G.create_character("Tess", DBn.RACES.keys()[0], G.start_guild(), stats, "good")
	c["level"] = 8
	G.party = [c]
	G.roster = {"Tess": c}
	G.active = 0
	G.depth = 0

	# --- Putting an item on and off does not identify it (and it is the selected copy) ---
	_empty(c)
	var k := _put(G, c, "m9001", 0, 0)
	_ok(G.id_level_at(c, k) == 0, "klingen er uidentificeret i tasken")
	var said: String = G.equip_item(c, "m9001", k)
	_ok(String(c["weapon"]) == "m9001", "klingen er taget på (%s)" % said)
	_ok(not said.contains("Test Blade"), "beskeden røber ikke navnet på en uidentificeret ting (%s)" % said)
	_ok(G.worn_id_level(c, "weapon") == 0, "på kroppen er den stadig uidentificeret")
	G.unequip_slot(c, "weapon")
	_ok(c["bag"] == ["m9001"] and G.id_level_at(c, 0) == 0, "tilbage i tasken er den stadig uidentificeret")
	_ok(G.id_level("m9001") == 0, "og hvad man ved om slagsen, er ikke ændret")
	# An old character without eqidl: what it wears counts as known.
	_empty(c)
	c["weapon"] = "m9001"
	_ok(G.worn_id_level(c, "weapon") == 3, "båret udstyr fra før rettelsen regnes som identificeret")

	# --- Charges follow the individual copy ---
	_empty(c)
	var r1 := _put(G, c, "m9002", 5, 3)
	var r2 := _put(G, c, "m9002", 2, 3)
	_ok(G.item_use_problem(c, "m9002", "", r2) == "", "den anden stav kan bruges")
	G.spend_charge(c, "m9002", "", r2)
	_ok(G.charges_at(c, r1) == 5 and G.charges_at(c, r2) == 1, "ladningen går fra den valgte stav (5 og 1)")
	var used: String = G.spend_charge(c, "m9002", "", r2)
	_ok(c["bag"] == ["m9002"] and G.charges_at(c, 0) == 5 \
			and (used.contains("used up") or used.contains("brugt op")),   # the text follows the language
		"den tomme stav forsvinder, og den fulde står tilbage med 5")
	_empty(c)
	_put(G, c, "m9003", 4, 3)
	var g2 := _put(G, c, "m9003", 1, 1)
	G.equip_item(c, "m9003", g2)
	_ok(String(c["ring"]) == "m9003" and int(c["eqch"]["ring"]) == 1 and G.worn_id_level(c, "ring") == 1,
		"den valgte ring tages på med sine egne ladninger og sin identifikation")
	_ok(c["bag"] == ["m9003"] and G.charges_at(c, 0) == 4 and G.id_level_at(c, 0) == 3, "den anden ring er urørt i tasken")
	G.destroy_held(c, ["worn", "ring"])
	_ok(String(c["ring"]) == "" and not c["eqch"].has("ring") and not c["eqidl"].has("ring"),
		"en ødelagt ring på kroppen efterlader hverken ladninger eller identifikation")

	# --- Monsters' destruction and quicksand also hit what you wear ---
	_empty(c)
	c["weapon"] = "m9001"
	c["ring"] = "m9003"
	var out := []
	var mon := {"name": "Rust Monster", "dex": 0, "matk": 1}
	for i in 4000:
		G._after_hit_items(mon, c, 0, out, 1 << 12, 1, 99, 1, false)
		if String(c["weapon"]) == "" or String(c["ring"]) == "":
			break
	_ok(String(c["weapon"]) == "" or String(c["ring"]) == "", "et monster kan ødelægge båret udstyr (%s)" % ", ".join(out))
	_empty(c)
	c["weapon"] = "m9001"
	c["hp"] = 999999
	c["max_hp"] = 999999
	G.depth = 25
	for i in 4000:
		G.water_tick(c, Levels.QUICKSAND)
		if String(c["weapon"]) == "":
			break
	_ok(String(c["weapon"]) == "", "kviksand kan tage båret udstyr")
	# The guilds' quest items can be neither destroyed nor stolen.
	_empty(c)
	for i in 39:
		_put(G, c, "m9005", 0, 3)
	for i in 300:
		G.water_tick(c, Levels.QUICKSAND)
		G._after_hit_items(mon, c, 0, out, (1 << 12) | (1 << 13), 100, 99, 1, false)
	_ok(c["bag"].size() == 39, "gildernes ting kan hverken ødelægges eller stjæles")
	G.depth = 0
	c["hp"] = int(c["max_hp"])

	# --- The thief and the pack's first slot ("Fix: Thief's Reach") ---
	for fix in [false, true]:
		D.fix_theft = fix
		var first := 0
		var other := 0
		for i in 3000:
			_empty(c)
			_put(G, c, "m9002", 5, 3)
			for j in 4:
				_put(G, c, "m9001", 0, 3)
			c["gold"] = 0
			var o2 := []
			G._after_hit_items({"name": "Thief", "matk": 1}, c, 0, o2, 1 << 13, 100, 1, 1, false)
			if c["bag"].size() == 4:
				if String(c["bag"][0]) == "m9002":
					other += 1
				else:
					first += 1
		if fix:
			_ok(first > 0 and other > 0, "til: tyven kan også tage den første ting (%d første, %d andre)" % [first, other])
		else:
			_ok(first == 0 and other > 0, "fra (originalen): den første ting bliver aldrig stjålet (%d første, %d andre)" % [first, other])
	D.fix_theft = false

	# --- A companion's spell and magic immunity ("Fix: Companion Spells") ---
	DBn.SPELLS["t_bolt"] = {"name": "Test Bolt", "type": "dmg_one", "dmg2": 20, "special": 2, "resist": -1, "effect": 0}
	var immune := {"glvl": 60, "pflags": 4}
	var plain := {"glvl": 60, "pflags": 0}
	for fix in [false, true]:
		D.fix_comp_spell = fix
		var own := 0
		var target := 0
		for i in 40:
			own += int(G.companion_spell_hits("t_bolt", immune, plain, "monster", {}))
			target += int(G.companion_spell_hits("t_bolt", plain, immune, "monster", {}))
		if fix:
			_ok(own > 0 and target == 0, "til: det er monstrets immunitet, der tæller (%d, %d)" % [own, target])
		else:
			_ok(own == 0 and target > 0, "fra (originalen): det er ledsagerens egen immunitet, der tæller (%d, %d)" % [own, target])
	D.fix_comp_spell = false
	DBn.SPELLS.erase("t_bolt")

	# --- The monster classes' chances ("Fix: Monster Class Odds") ---
	var v := [10.0, 30.0, 60.0]
	_ok(G.class_pick(v, 100.0, 5.0, false) == 0 and G.class_pick(v, 100.0, 5.0, true) == 0, "første klasse rammes ens")
	_ok(G.class_pick(v, 100.0, 15.0, false) == 1 and G.class_pick(v, 100.0, 35.0, false) == 2,
		"fra (originalen): den første vægt tæller dobbelt (grænser 10, 20, 50)")
	_ok(G.class_pick(v, 100.0, 55.0, false) == -1, "fra (originalen): over 50 rammer ingen (den sidste vælges af kalderen)")
	_ok(G.class_pick(v, 100.0, 35.0, true) == 1 and G.class_pick(v, 100.0, 45.0, true) == 2 and G.class_pick(v, 100.0, 99.0, true) == 2,
		"til: hver klasse har sin egen vægt (grænser 10, 40, 100)")

	# --- Forfeited quest ("Fix: Forfeit Quest Hit Points") ---
	var diffs := []
	var ok_run := true
	for seed_no in 40:
		var res := []
		for fix in [false, true]:
			D.fix_forfeit = fix
			var q: Dictionary = c.duplicate(true)
			_empty(q)
			q["level"] = 10
			q["guild_levels"] = {String(q["guild"]): 10}
			q["max_hp"] = 200
			q["hp"] = 200
			q["xp"] = G.xp_for(q, 11) - 1
			q["quest"] = {"type": "kill", "ref": 1, "name": "Rat", "need": 1, "have": 0}
			G.rng.seed = 1000 + seed_no
			G.forfeit_quest(q)
			if int(q["level"]) >= 10:
				ok_run = false
			res.append(int(q["max_hp"]))
		diffs.append(int(res[0]) - int(res[1]))
	D.fix_forfeit = false
	G.rng.randomize()
	var even := true
	var some := false
	for d in diffs:
		if int(d) < 0 or int(d) % 2 != 0:
			even = false
		if int(d) > 0:
			some = true
	_ok(ok_run, "questen kan opgives i testen")
	_ok(even and some, "til: hver tilfældig del tager to hits mere tilbage end i originalen (%s)" % str(diffs.slice(0, 12)))

	# --- Total Exp. does not count the first gain twice ---
	c.erase("total_xp")
	c["level"] = 8
	c["xp"] = 100
	c["alive"] = true
	G.give_xp(c, 50)
	_ok(int(c["xp"]) == 150 and int(c["total_xp"]) == 150, "Total Exp. følger erfaringen (%d og %d)" % [int(c["xp"]), int(c["total_xp"])])

	# --- Cursed items do not become a quest ---
	var bad := 0
	var got := 0
	for i in 400:
		var qi: String = G._quest_item(10)
		if qi != "":
			got += 1
		if qi == "m9004":
			bad += 1
	_ok(got > 0 and bad == 0, "en forbandet ting kan ikke blive en quest (%d valg, %d forbandede)" % [got, bad])

	# --- The tavern's bounty ---
	_empty(c)
	G.known_items = {}
	G.tavern = {}
	var b1 := {"id": 1, "kind": "kill", "ref": 7, "name": "Rat", "done": true, "item": "m9001", "gold": 0}
	T.data()["bounties"].append(b1)
	T.turn_in(b1)
	_ok(c["bag"] == ["m9001"] and G.id_level_at(c, 0) == 3, "belønningen ligger i tasken og er identificeret")
	_empty(c)
	for i in 39:
		_put(G, c, "m9001", 0, 3)
	var b2 := {"id": 2, "kind": "capture", "ref": 7, "name": "Rat", "done": false, "item": "m9003", "gold": 0}
	T.data()["bounties"].append(b2)
	c["companions"] = [{"name": "Rat", "ref": 7, "hp": 5, "max_hp": 5, "alive": true}]
	var no_room: String = T.turn_in(b2)
	_ok(c["bag"].size() == 39 and c["companions"].size() == 1 and T.data()["bounties"].has(b2),
		"med fuld taske gives ledsageren ikke fra sig (%s)" % no_room)
	c["bag"].pop_back()
	c["companions"] = [{"name": "Rat", "ref": 7, "hp": 0, "max_hp": 5, "alive": true, "carried": true}]
	var dead_one: String = T.turn_in(b2)
	_ok(c["companions"].size() == 1 and T.data()["bounties"].has(b2), "en falden ledsager tæller ikke som levende (%s)" % dead_one)
	c["companions"] = [{"name": "Rat", "ref": 7, "hp": 5, "max_hp": 5, "alive": true}]
	T.turn_in(b2)
	_ok(c["companions"].is_empty() and c["bag"].has("m9003") and not T.data()["bounties"].has(b2), "en levende ledsager udløser dusøren")
	c.erase("companions")

	# --- Anti-magic and fog are read from the map where the party stands ---
	G.depth = 1
	G.pos = Vector2i(0, 0)
	G._sq_level = {"w": 3, "h": 1, "cells": [Levels.ANTI_MAGIC, Levels.FOG, 0]}
	G._sq_key = "%d|%d|%d|%s" % [1, G.base_seed, DBn.MAPS.size(), DBn.mordor_source]
	_ok(G.anti_magic and not G.in_fog, "på et anti-magisk felt")
	G.pos = Vector2i(1, 0)
	_ok(G.in_fog and not G.anti_magic, "på et tågefelt")
	G.pos = Vector2i(2, 0)
	_ok(not G.anti_magic and not G.in_fog, "på et almindeligt felt")
	G.pos = Vector2i(0, 0)
	G.depth = 0
	_ok(not G.anti_magic and not G.in_fog, "i byen er der hverken anti-magi eller tåge")
	G._sq_level = {}
	G._sq_key = ""

	for id in FAKE:
		DBn.ITEMS.erase(id)
	D.fix_theft = bool(was["fix_theft"])
	D.fix_comp_spell = bool(was["fix_comp_spell"])
	D.fix_forfeit = bool(was["fix_forfeit"])
	G.party = []
	G.roster = {}
	G.tavern = {}
	_unstash()
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

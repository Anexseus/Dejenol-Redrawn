extends SceneTree
## Danish mode: lists text in the controller sheet, spell details, tavern and town that the
## Danish translation leaves unchanged and still looks English. Prints "EN| text" lines.
## Uses the player's data cache when it is there (/mnt/user-data/uploads/Mordor/mordor_data.json).

var seen := {}
var rx := RegEx.new()


func chk(s: String) -> void:
	for line in s.split("\n"):
		var t := line.strip_edges()
		if t == "" or seen.has(t):
			continue
		seen[t] = true
		var out := Lang.msg(t)
		if out == t and rx.search(t) != null:
			print("EN| ", t)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	rx.compile("\\b(the|of|and|you|from|with|on|is|are|Kill|Return|Class|Points|Level|Spell|Name|Guild|Hits|Stats|Str|Int|Wis|Con|Cha|Dex|Age|Experience|Gold|Day|Total|Died|Quest|None|Box|Trapped|day|week|Resist|Current|Male|Female|Alone|Magical|offering|gold|COMBAT|Character|Carrying|Status)\\b")
	var db = root.get_node("DB")
	var game = root.get_node("Game")
	var path := "/mnt/user-data/uploads/Mordor/mordor_data.json"
	Lang.set_language("da")
	if FileAccess.file_exists(path):
		db.apply_mordor(JSON.parse_string(FileAccess.get_file_as_string(path)))
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var c: Dictionary = game.create_character("Aldric", db.RACES.keys()[0], game.start_guild(), stats, "good")
	game.party = [c]
	game.roster = {"Aldric": c}
	c["ail"] = {"seeinv": 1, "levitate": 1, "protect": 2, "invis": 1, "poison": 1}
	var ps = load("res://scripts/pad_sheet.gd").new()
	root.add_child(ps)
	for tab in ["buffers", "comp", "spells", "items"]:
		var rows: Array = ps.pad_rows(tab)
		for r in rows:
			chk(String(r.get("text", "")))
			chk(String(r.get("sub", "")))
			var d = ps.pad_detail(tab, r)
			if d is String:
				chk(String(d))
	var page = ps.pad_page("char")
	for l in page.find_children("*", "Label", true, false):
		chk(l.text)
	page.free()
	for sid in db.SPELLS:
		chk(load("res://scripts/pad_sheet.gd")._spell_detail(c, String(sid)))
	var tav = load("res://scripts/tavern.gd")
	for b in [{"kind": "kill", "name": "Dværg", "level": 3, "gold": 200000, "patron": "The city"},
			{"kind": "return", "name": "Kriger", "level": 2, "gold": 190000, "done": true, "by": "Aldric"}]:
		chk(tav.short_text(b))
		chk(tav.long_text(b))
	c["hp"] = 1
	chk(game.rest_in_town(c))
	chk(game.age_text(10))
	for st in game.STATE_NAMES:
		chk(String(st))
	for t in ["Kill Dværg on lev 3, offering 200.000 gold", "Return with Horda-kæmpe on lev 2, offering a Svævningens ring",
			"Aldric rested for 1 week(s) and 3 day(s).", "Points: 227 (you have 100)", "14 from Nomade", "Box", "Not Trapped"]:
		print("DA| ", t, " -> ", Lang.msg(t))
	# Library pages at every grade, written in Danish directly.
	var mons: Array = game.monster_table().slice(0, 12)
	var items: Array = db.ITEMS.keys().slice(0, 12)
	for k in [1, 2, 3, 4]:
		for m in mons:
			game.library["m:%d" % int(m.get("ref", -1))] = {"k": k, "who": "Aldric", "deaths": 2, "seen": 5, "loc": "3,4,2", "last": 1}
			chk(game.lib_monster_text(m))
		for id in items:
			game.library["i:" + game.base_of(String(id))] = {"k": k, "who": "", "seen": 2, "from": "", "loc": "2", "last": game.lib_today()}
			chk(game.lib_item_text(String(id)))
	if not mons.is_empty():
		print("DA| ", game.lib_monster_text(mons[0]))
	if not items.is_empty():
		print("DA| ", game.lib_item_text(String(items[0])))
	# Unidentified items show their type name.
	for id in db.ITEMS:
		for lvl in [0, 1]:
			var lab: String = game.label_for_level(String(id), lvl)
			if lab in game.ITEM_TYPE_NAMES or lab in game.ITEM_DESC_NAMES:
				if not (lab in game.ITEM_TYPE_NAMES_DA or lab in game.ITEM_DESC_NAMES_DA):
					print("EN| ", lab)
	# Messages that are joined on one line (tomes, raise, traps) are translated one by one.
	var joined: String = game.join_msgs(["\"Christian\" had his Smidighed increased by 1.", game.age_text(28),
		"The Smidighedens bog (g) is used up."])
	print("DA| ", joined)
	chk(joined)
	print("DA| ", Lang.msg("A WARNING!\nYour combined experience is below that which is recommended.\n"
		+ "Our requirements for advancement may be too difficult for you at this point.\n\nJoin the Kriger's guild?"))
	print("DA| ", game.guild_info_text(c))
	print("DA| ", game.guild_greeting(c, game.start_guild()))
	print("SWEEP DONE")
	Lang.set_language("en")
	quit()

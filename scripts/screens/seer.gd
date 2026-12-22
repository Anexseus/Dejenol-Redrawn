extends BaseScreen
## The Seer (FRMSEEK.BAS via OpenDejenol): finds monsters, items and people in the dungeon for a fee.
## The price is 132,567.52 × Log(level + 1) × level (for monsters plus up to a quarter and
## halved), he only reaches down to level 12, and the deeper, the more often he fails. A monster
## is found in an area where its class can come (or three times out of four in its lair),
## and he is up to four squares off each way. For an item he names up to three monsters
## that can carry it (FRMSEEK.BAS:262-317, OpenDejenol Seer.Carriers).

const DEEPEST := 12

var box: VBoxContainer
var filter: LineEdit
var answer: Label
var offer_box: HBoxContainer


func _ready() -> void:
	build("Seer", "The Seer of Mordor can locate characters, creatures and items in the depths of the dungeon - for a fee.", "seer")
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(p)
	var outer := UI.vbox(6)
	p.add_child(outer)
	answer = UI.wrap_label("", 15, UI.TEXT)
	outer.add_child(answer)
	offer_box = UI.hbox(8)
	outer.add_child(offer_box)
	var row := UI.hbox(6)
	outer.add_child(row)
	row.add_child(UI.label("Name:", 16))
	filter = LineEdit.new()
	filter.custom_minimum_size.x = 220
	filter.placeholder_text = "creature, item or character"
	filter.text_changed.connect(func(_t): _refresh())
	row.add_child(filter)
	box = UI.vbox(4)
	outer.add_child(box)
	_refresh()


func _monsters() -> Array:
	var out := []
	var seen := {}
	for m in DB.MONSTER_LIST:
		var nm := String(m["name"])
		if seen.has(nm):
			continue
		seen[nm] = true
		out.append(m)
	out.sort_custom(func(a, b): return String(a["name"]) < String(b["name"]))
	return out


func _refresh() -> void:
	update_gold()
	UI.clear(box)
	if DB.MAPS.is_empty():
		box.add_child(UI.wrap_label(Lang.t("Seeren ser kun tåge. (Hun kan kun se i Mordors egne kort – indlæs dem på titelskærmen.)"), 15, UI.DIM))
		return
	var f := filter.text.strip_edges().to_lower()
	# People in the dungeon.
	for nm in Game.roster:
		var c: Dictionary = Game.roster[nm]
		if f != "" and not String(nm).to_lower().begins_with(f):
			continue
		var line := UI.hbox(6)
		box.add_child(line)
		line.add_child(UI.expand(UI.label("%s (character)" % nm, 15)))
		line.add_child(UI.button("Locate", _locate_char.bind(String(nm))))
	if f == "":
		box.add_child(UI.label("Type the start of a creature's or an item's name to search for it.", 14, UI.DIM))
		return
	var shown := 0
	for m in _monsters():
		if not String(m["name"]).to_lower().begins_with(f):
			continue
		shown += 1
		if shown > 40:
			box.add_child(UI.label(Lang.t("… skriv mere af navnet for at se resten."), 14, UI.DIM))
			break
		var line := UI.hbox(6)
		box.add_child(line)
		line.add_child(UI.expand(UI.label(String(m["name"]), 15)))
		line.add_child(UI.button("Search", _offer_monster.bind(m)))
	# Items: from record 0 in the original's order (FRMSEEK.BAS:224-233).
	for iid in Game._items_in_order():
		if shown > 40:
			break
		var it: Dictionary = DB.ITEMS[iid]
		if not String(it["name"]).to_lower().begins_with(f):
			continue
		shown += 1
		if shown > 40:
			box.add_child(UI.label(Lang.t("… skriv mere af navnet for at se resten."), 14, UI.DIM))
			break
		var line := UI.hbox(6)
		box.add_child(line)
		line.add_child(UI.expand(UI.label("%s (item)" % it["name"], 15)))
		line.add_child(UI.button("Search", _offer_item.bind(String(iid))))


# --- Controller (PadBuilding): categories and alphabetical lists instead of typing -------

func pad_tab_icon(id: String) -> Texture2D:
	return PadHud.tex({"creatures": "cat_creatures", "items": "cat_items", "chars": "cat_characters"}.get(id, ""))


func pad_tabs() -> Array:
	return [["creatures", "Creatures"], ["items", "Items"], ["chars", "Characters"]]


## The names in the category, alphabetically: [[name, Callable, id], ...].
func _pad_entries(cat: String) -> Array:
	var out := []
	match cat:
		"chars":
			for nm in Game.roster:
				out.append([String(nm), _locate_char.bind(String(nm)), ""])
		"creatures":
			for m in _monsters():
				out.append([String(m["name"]), _offer_monster.bind(m), "", m])
		_:
			var seen := {}
			for iid in Game._items_in_order():
				var nm := String(DB.ITEMS[iid]["name"])
				if seen.has(nm):
					continue
				seen[nm] = true
				out.append([nm, _offer_item.bind(String(iid)), String(iid)])
	out.sort_custom(func(a, b): return String(a[0]).naturalnocasecmp_to(String(b[0])) < 0)
	return out


func pad_rows(cat: String) -> Array:
	var out := []
	if DB.MAPS.is_empty():
		return out
	for e in _pad_entries(cat):
		var r := {"text": String(e[0]), "cb": e[1]}
		# The pictures are only loaded when the row is shown (PadBuilding loads a few at a time).
		if String(e[2]) != "":
			r["icon_fn"] = MordorPics.item_icon.bind(String(e[2]))
		elif e.size() > 3:
			r["icon_fn"] = MordorPics.monster_texture.bind(e[3])
		out.append(r)
	return out


func pad_detail(cat: String, r: Dictionary) -> String:
	if DB.MAPS.is_empty():
		return Lang.t("Seeren ser kun tåge. (Hun kan kun se i Mordors egne kort – indlæs dem på titelskærmen.)")
	if r.is_empty():
		return ""
	var what: String = {"creatures": "creature", "items": "item", "chars": "character"}.get(cat, "")
	return "[b]%s[/b]\n\n%s" % [r["text"], tr("Ask the Seer to find the %s in the depths.") % tr(what)]


func _offer_open() -> bool:
	for b in offer_box.get_children():
		if b is Button:
			return true
	return false


func pad_actions(_cat: String, r: Dictionary) -> Array:
	if _offer_open():
		var yes: Button = offer_box.get_child(0)
		return [["A", "Yes", func(): yes.pressed.emit()]]
	if r.is_empty():
		return []
	return [["A", "Search", r["cb"]]]


func pad_back() -> bool:
	if _offer_open():
		_clear_offer()
		answer.text = ""
		return true
	return false


func pad_back_text() -> String:
	return "No" if _offer_open() else ""


func pad_message() -> String:
	return answer.text


func _clear_offer() -> void:
	UI.clear(offer_box)


func _offer(text: String, fee: int, on_yes: Callable) -> void:
	_clear_offer()
	answer.text = text
	answer.add_theme_color_override("font_color", UI.TEXT)
	var yes := UI.button("Yes", func():
		_clear_offer()
		if not Game.pay(Game.active_char(), fee):
			_tell("Not enough gold!")
			return
		update_gold()
		on_yes.call()
		Game.save_game())
	offer_box.add_child(yes)
	offer_box.add_child(UI.button("No", func():
		_clear_offer()
		answer.text = ""))


func _tell(text: String) -> void:
	_clear_offer()
	answer.text = text
	answer.add_theme_color_override("font_color", UI.TEXT)


func _offer_monster(m: Dictionary) -> void:
	var level := maxi(1, int(m.get("found", m.get("mlevel", 1))))
	if level > DEEPEST:
		_tell("Unfortunately, this creature dwells beyond the reach of my powers.")
		return
	var fee0 := 132567.52 * log(level + 1.0) * level
	var fee := int((fee0 + Game.rng.randf() * fee0 / 4.0) / 2.0)
	_offer("I can sense the general presense of a creature known as '%s' somewhere in the depths below.  A small fee of %s gold will be required to do the search.\nDo you accept?" % [m["name"], Game.fmt(fee)],
		fee, _search_monster.bind(m, level))


func _search_monster(m: Dictionary, level: int) -> void:
	Sound.play("MAGIC")
	if Game.rng.randi_range(1, 100) < level * 5:
		if Game.rng.randf() * 100.0 >= level * 5:
			_tell("I can detect the presense of this creature starting somewhere on level %d, but that is all.\nAnother try may reveal more information." % level)
		else:
			_tell("I cannot locate a general place for this creature.  Another try may work, though.")
		return
	if level > DB.MAPS.size():
		_tell("I am unable to detect the creature in the depths below. ")
		return
	var spot := _locate(DB.MAPS[level - 1], m)
	if spot.is_empty():
		_tell("I am unable to detect the creature in the depths below. ")
		return
	var mp: Dictionary = DB.MAPS[level - 1]
	var x := int(spot[0])
	var y := int(spot[1])
	# sub321C: up to four squares off, each way.
	x = x - int(Game.rng.randf() * 5) if Game.rng.randi_range(0, 1) == 1 else x + int(Game.rng.randf() * 5)
	y = y - int(Game.rng.randf() * 5) if Game.rng.randi_range(0, 1) == 1 else y + int(Game.rng.randf() * 5)
	x = clampi(x, 1, int(mp["w"]))
	y = clampi(y, 1, int(mp["h"]))
	var how := "almost always seen" if spot[3] else _commonality(int(spot[2]))
	var text := "I detect the possible presense of the creature known as '%s' in the area of %d,%d,%d.\nI also sense that creatures of this general type are %s in this area." % [m["name"], x, y, level, how]
	_mark(level, Game.seer_cell(level, x, y))
	if Game.rng.randf() * 100.0 < 75.0:
		text += "\nI can also detect that this creature is %s seen among its type." % _frequency(int(m.get("mchance", 50)))
	_tell(text)


func _offer_item(iid: String) -> void:
	var it: Dictionary = DB.ITEMS[iid]
	var level := int(it.get("level", 0))
	if level > DEEPEST:
		_tell("Unfortunately, this item is found on a level beyond the reach of my powers.")
		return
	var fee0 := 132567.52 * log(level + 1.0) * level
	var fee := int((fee0 + Game.rng.randf() * fee0 / 4.0) / 2.0)
	_offer("I can sense the general presense of a creature who may carry the item known as '%s' somewhere in the depths below.  A small fee of %s gold will be required to do the search.\nDo you accept?" % [it["name"], Game.fmt(fee)],
		fee, _search_item.bind(it, level))


func _search_item(it: Dictionary, level: int) -> void:
	Sound.play("MAGIC")
	if Game.rng.randi_range(1, 100) < level * 5:
		if Game.rng.randf() * 100.0 >= level * 5:
			_tell("I can detect this item starting to be found somewhere on level %d, but that is all.\nAnother try may reveal more information." % level)
		else:
			_tell("I cannot locate a creature who may have this item.  Another try may work, though.")
		return
	_tell(carriers_text(carriers(it)))


## Seer.Carriers (FRMSEEK.BAS:262-290): a monster can carry the item if one of its eleven
## treasure records is the item's type and its drop level is from the item's level and up to two
## deeper (the band is rolled once), or if a record is exactly this item (-(id + 2), "very strong").
## One line per record, as in the original. Gives [[name, sure], ...].
func carriers(it: Dictionary) -> Array:
	var band := Game.rng.randi_range(0, 2)
	var floor_lv := int(it.get("level", 0))
	var itype := int(it.get("itype", -1))
	var rid := int(it.get("rid", -1))
	var found := []
	for m in DB.MONSTER_LIST:
		if int(m.get("mid", m.get("id", 0))) == 0:
			continue
		var dl := int(m.get("droplvl", 0))
		for e in m.get("drops", []):
			var entry := int(e)
			var hit := entry == itype and dl >= floor_lv and dl <= floor_lv + band
			var certain := entry < -1 and absi(entry) - 2 == rid
			if hit or certain:
				found.append([String(m["name"]), certain])
	return found


## FRMSEEK.BAS:292-317: a random share of the finds, at most three and at least one; a draw
## that hits one already named gives nothing.
func carriers_text(found: Array) -> String:
	if found.is_empty():
		return "I was unable to sense the presense of a creature who specifically carries such an item."
	var take := Game.round_even(found.size() - Game.rng.randf() * found.size())
	take = clampi(take, 1, mini(3, found.size()))
	var used := {}
	var names := []
	for i in take:
		var pick := Game.rng.randi_range(0, found.size() - 1)
		if used.has(pick):
			continue
		used[pick] = true
		names.append(String(found[pick][0]) + (Lang.msg(" (very strong)") if found[pick][1] else ""))
	return "The creature(s) known as %s come to me as possible carriers for the item you seek." % Lang.msg(" and ").join(names)


## Seer.Locate: go through the level one column at a time. The monster's lair ends the search three
## times out of four; otherwise a random one of the areas where its class can come.
## Gives [x, y, classes in the area, lair] (1-based) or [].
func _locate(mp: Dictionary, m: Dictionary) -> Array:
	var w := int(mp["w"])
	var h := int(mp["h"])
	var areas: Array = mp.get("areas", [])
	var lairs: Dictionary = mp.get("lairs", {})
	var masks: Dictionary = mp.get("masks", {})
	var mid := int(m.get("mid", m.get("id", -1)))
	var bit := 1 << int(m.get("mtype", 0))
	var previous := 0
	var listed := {0: true}
	var cands := []
	for x in w:
		for y in h:
			var idx := y * w + x
			if idx >= areas.size():
				continue
			var id := int(areas[idx])
			if id == previous:
				continue
			previous = id
			var key := str(id)
			if int(lairs.get(key, 0)) > 0 and int(lairs[key]) == mid and Game.rng.randf() * 100.0 < 75.0:
				return [x + 1, y + 1, 0, true]
			var mask := int(masks.get(key, 0))
			if (mask & bit) == 0 or listed.has(id):
				continue
			listed[id] = true
			var classes := 0
			for c in 32:
				if (mask & (1 << c)) != 0:
					classes += 1
			cands.append([x + 1, y + 1, classes, false])
	if cands.is_empty():
		return []
	return cands[Game.rng.randi_range(0, cands.size() - 1)]


## A specific place from the Seer goes on the automap as a marker (Game.seer_mark).
func _mark(level: int, cell: Vector2i) -> void:
	Game.set_seer_mark(level, cell)
	Game.save_world()


func _commonality(n: int) -> String:
	if n <= 2:
		return "very common"
	if n <= 4:
		return "fairly common"
	if n <= 7:
		return "uncommon"
	if n <= 11:
		return "rare"
	return "almost unheard of"


func _frequency(ch: int) -> String:
	if ch <= 2:
		return "almost never"
	if ch <= 8:
		return "very rarely"
	if ch <= 15:
		return "rarely"
	if ch <= 35:
		return "uncommonly"
	if ch <= 50:
		return "commonly"
	return "very commonly"


func _locate_char(nm: String) -> void:
	var c: Dictionary = Game.roster.get(nm, {})
	if c.is_empty():
		return
	var lv := int(c.get("loc", [0])[0])
	if lv <= 0:
		_tell("Do you mock my abilities?!\nThey are here in the city!")
		return
	var fee := int(132567.52 * log(lv + 1.0) * lv)
	_offer("I can feel their presense.  I will need %s gold to attempt to locate %s.\nIs this acceptable?" % [Game.fmt(fee), nm],
		fee, func():
			Sound.play("MAGIC")
			var need := lv * 3
			var roll := Game.rng.randi_range(1, 100)
			if roll < need:
				_tell("I can detect them somewhere on level %d, but I've lost connection." % lv if roll + 10 >= need \
					else "I cannot locate \"%s\".  Another try may work, though." % nm)
				return
			# The same coordinates as the dungeon's display: y is counted north from 1.
			var oy := int(c["loc"][2]) + 1
			if lv <= DB.MAPS.size():
				oy = int(DB.MAPS[lv - 1]["h"]) - int(c["loc"][2])
			var t := "I have detected \"%s\" at: %d,%d,%d." % [nm, int(c["loc"][1]) + 1, oy, lv]
			_mark(lv, Vector2i(int(c["loc"][1]), int(c["loc"][2])))
			if not c["alive"]:
				t += "\nI also feel that they are among the dead."
			_tell(t))

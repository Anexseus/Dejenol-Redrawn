extends BaseScreen
## Seeren (FRMSEEK.BAS via OpenDejenol): finder monstre, genstande og personer i dybet mod betaling.
## Prisen er 132.567,52 × Log(niveau + 1) × niveau (for monstre plus op til en fjerdedel og
## halveret), han når kun ned til niveau 12, og jo dybere, jo oftere fejler han. Et monster
## findes i et område, hvor dets klasse kan komme (eller tre gange ud af fire i dets hule),
## og han tager op til fire felter fejl hver vej. For en genstand nævner han op til tre monstre,
## der kan bære den (FRMSEEK.BAS:262-317, OpenDejenol Seer.Carriers).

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
	if UI.pad_ui:
		_build_pad(outer)
		row.visible = false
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
	if UI.pad_ui:
		_pad_refresh()
		return
	var f := filter.text.strip_edges().to_lower()
	# Personer i dybet.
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
	# Genstande: fra post 0 i originalens rækkefølge (FRMSEEK.BAS:224-233).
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


# --- Controller: kategorier og bogstaver i stedet for at skrive -------------------------

const PAD_CATS := [["creatures", "Creatures"], ["items", "Items"], ["chars", "Characters"]]
var pad_cat := "creatures"
var pad_letter := ""
var cat_row: HBoxContainer
var letter_grid: GridContainer


func _build_pad(outer: VBoxContainer) -> void:
	var sc := content.get_parent() as ScrollContainer
	if sc != null:
		sc.follow_focus = true
	cat_row = UI.hbox(8)
	outer.add_child(cat_row)
	letter_grid = GridContainer.new()
	letter_grid.columns = 13
	letter_grid.add_theme_constant_override("h_separation", 4)
	letter_grid.add_theme_constant_override("v_separation", 4)
	outer.add_child(letter_grid)


## LB/RB i byen: næste eller forrige kategori.
func pad_tab(d: int) -> void:
	var i := 0
	for k in PAD_CATS.size():
		if PAD_CATS[k][0] == pad_cat:
			i = k
	pad_cat = String(PAD_CATS[posmod(i + d, PAD_CATS.size())][0])
	pad_letter = ""
	_refresh()
	_pad_focus_letters()


func pad_prompts() -> Array:
	return [["LB RB", "Category"]]


func _pad_focus_letters() -> void:
	if letter_grid == null:
		return
	for b in letter_grid.get_children():
		if b is Button and not (b as Button).disabled:
			(b as Button).grab_focus()
			return


## Navnene i kategorien, alfabetisk: [[navn, Callable], ...].
func _pad_entries() -> Array:
	var out := []
	match pad_cat:
		"chars":
			for nm in Game.roster:
				out.append([String(nm), _locate_char.bind(String(nm))])
		"creatures":
			for m in _monsters():
				out.append([String(m["name"]), _offer_monster.bind(m)])
		_:
			var seen := {}
			for iid in Game._items_in_order():
				var nm := String(DB.ITEMS[iid]["name"])
				if seen.has(nm):
					continue
				seen[nm] = true
				out.append([nm, _offer_item.bind(String(iid))])
	out.sort_custom(func(a, b): return String(a[0]).naturalnocasecmp_to(String(b[0])) < 0)
	return out


func _pad_refresh() -> void:
	UI.clear(cat_row)
	for e in PAD_CATS:
		var on := String(e[0]) == pad_cat
		var bt := UI.tab_button(String(e[1]), on, func():
			pad_cat = String(e[0])
			pad_letter = ""
			_refresh()
			_pad_focus_letters())
		var ic := PadHud.tex("cat_" + ("characters" if e[0] == "chars" else String(e[0])))
		if ic != null:
			bt.icon = ic
			bt.expand_icon = true
			bt.custom_minimum_size = Vector2(150, 40)
		bt.focus_mode = Control.FOCUS_ALL
		cat_row.add_child(bt)
	var all := _pad_entries()
	# Bogstaver: kun dem, der har navne, kan vælges.
	var have := {}
	for e in all:
		have[String(e[0]).substr(0, 1).to_upper()] = true
	UI.clear(letter_grid)
	for code in range(65, 91):
		var ch := String.chr(code)
		var lb := UI.button(ch, func():
			pad_letter = ch
			_refresh()
			_pad_focus_list(), 40)
		lb.disabled = not have.has(ch)
		lb.focus_mode = Control.FOCUS_ALL
		if ch == pad_letter:
			lb.add_theme_color_override("font_color", UI.GOLD)
		letter_grid.add_child(lb)
	if pad_cat == "chars":
		pad_letter = ""   # få navne: alle vises
	elif pad_letter == "":
		box.add_child(UI.label(Lang.t("Vælg et bogstav."), 15, UI.DIM))
		return
	for e in all:
		if pad_letter != "" and not String(e[0]).to_upper().begins_with(pad_letter):
			continue
		var b := UI.button(String(e[0]), e[1])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_ALL
		box.add_child(b)


func _pad_focus_list() -> void:
	for b in box.get_children():
		if b is Button:
			(b as Button).grab_focus()
			return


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
	if UI.pad_ui:
		yes.focus_mode = Control.FOCUS_ALL
		yes.grab_focus.call_deferred()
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
	# sub321C: op til fire felter ved siden af, hver vej.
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


## Seer.Carriers (FRMSEEK.BAS:262-290): et monster kan bære tingen, hvis en af dets elleve
## skatteposter er tingens type og dets drop-niveau ligger fra tingens niveau og op til to
## dybere (båndet slås én gang), eller hvis en post er netop denne ting (-(id + 2), "very strong").
## Én linje pr. post, som i originalen. Giver [[navn, sikker], ...].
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


## FRMSEEK.BAS:292-317: en tilfældig andel af fundene, højst tre og mindst én; en trækning,
## der rammer en allerede nævnt, giver ingenting.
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
		names.append(String(found[pick][0]) + (" (very strong)" if found[pick][1] else ""))
	return "The creature(s) known as %s come to me as possible carriers for the item you seek." % " and ".join(names)


## Seer.Locate: gå niveauet igennem en søjle ad gangen. Monstrets hule slutter søgningen tre
## gange ud af fire; ellers et tilfældigt af de områder, hvor dets klasse kan komme.
## Giver [x, y, klasser i området, hule] (1-baseret) eller [].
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


## Et konkret sted fra Seeren kommer på automappet som en markør (Game.seer_mark).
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
			# Samme koordinater som dybets visning: y tælles nordpå fra 1.
			var oy := int(c["loc"][2]) + 1
			if lv <= DB.MAPS.size():
				oy = int(DB.MAPS[lv - 1]["h"]) - int(c["loc"][2])
			var t := "I have detected \"%s\" at: %d,%d,%d." % [nm, int(c["loc"][1]) + 1, oy, lv]
			_mark(lv, Vector2i(int(c["loc"][1]), int(c["loc"][2])))
			if not c["alive"]:
				t += "\nI also feel that they are among the dead."
			_tell(t))

extends SceneTree
## The store's categories in the controller layout: LT/RT change category, left/right jump between
## types, Y changes character. Uses made-up items, so it needs no original data.
## Screenshots in /tmp/padshop_*.png (set PADSHOP_LANG=da for Danish).
const STOCK := [["Bronze Dagger", 1, 90], ["Steel Dagger", 1, 700], ["Cross of Life", 2, 60],
	["Bronze Sword", 3, 250], ["Steel Sword", 3, 1800], ["Oak Staff", 4, 120], ["Bronze Mace", 5, 300],
	["Steel Mace", 5, 1500], ["Bronze Battle Axe", 6, 400], ["Steel Battle Axe", 6, 2100],
	["War Hammer", 7, 900], ["Leather Armor", 8, 200], ["Bronze Chain Mail", 9, 800],
	["Bronze Plate Mail", 10, 2400], ["Bronze Shield", 11, 350], ["Leather Cap", 12, 40],
	["Bronze Helmet", 13, 260], ["Leather Gloves", 14, 50], ["Brown Cloak", 16, 80],
	["Bronze Bracers", 17, 210], ["Leather Girdle", 19, 45], ["Leather Boots", 20, 70],
	["Ring of Protection", 21, 15000], ["Amulet of Life", 22, 42000], ["Potion of Curing", 23, 5200],
	["Potion of Healing", 23, 101000], ["Potion of Sight", 23, 3000], ["Scroll of Control", 24, 12000],
	["Scroll of Kanji", 24, 6500], ["FlameStone", 29, 9000]]
var ok := true


func _initialize() -> void:
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _check(cond: bool, what: String) -> void:
	if not cond:
		print("FEJL: ", what)
		ok = false


func _key(btn: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
	await _wait(5)


func _trigger(axis: int) -> void:
	for v in [1.0, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = v
		Input.parse_input_event(e)
	await _wait(5)


func _shot(n: String) -> void:
	await _wait(12)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padshop_%s.png" % n)


func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var Names = load("res://scripts/da_names.gd")
	var da := OS.get_environment("PADSHOP_LANG") == "da"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	if da:
		load("res://scripts/lang.gd").set_language("da")
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	Gm.party = []
	Gm.roster = {}
	for nm in ["Aldric", "Freya"]:
		var c: Dictionary = Gm.create_character(nm, DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
		c["gold"] = 200000
		Gm.party.append(c)
		Gm.roster[nm] = c
	var proto: Dictionary = DBn.ITEMS[DBn.ITEMS.keys()[0]]
	for i in STOCK.size():
		var it := proto.duplicate(true)
		it.merge({"name": Names.ITEMS.get(STOCK[i][0], STOCK[i][0]) if da else STOCK[i][0], "name_en": STOCK[i][0],
			"itype": STOCK[i][1], "price": STOCK[i][2], "level": 0, "mordor": true, "rid": 900 + i}, true)
		DBn.ITEMS["t%d" % i] = it
		Gm.store_stock["t%d" % i] = {"u": 3, "g": 0, "n": 0, "e": 0}
	Dp.pad_layout = "always"
	load("res://scripts/pad.gd").layout_pad = true
	Gm.goto("town", {})
	await _wait(15)
	Gm.goto("shop", {})
	await _wait(15)
	var shop = main.current._popup
	var pb = shop.get_meta("pad_building")
	var all: int = pb.rows.size()
	_check(all == STOCK.size(), "All viser ikke alle varer (%d)" % all)
	_check(pb.cats.size() == 7, "tomme kategorier skal ikke vises: %s" % str(pb.cats.map(func(e): return e[0])))
	_check(main.current.pad_party.get_parent().get_child(0).modulate.a == 0.0, "båndet siger stadig LT = forrige")
	await _shot("all")
	await _trigger(JOY_AXIS_TRIGGER_RIGHT)
	_check(shop.pad_cat() == "weapons" and pb.rows.size() == 11, "RT viser ikke våben")
	_check(Gm.active == 0, "RT skiftede også karakter")
	var types: Array = pb.rows.map(func(r): return r["group"])
	var sorted := types.duplicate()
	sorted.sort()
	_check(types == sorted, "våben er ikke sorteret efter type")
	await _key(JOY_BUTTON_DPAD_DOWN)
	await _shot("weapons")
	await _key(JOY_BUTTON_DPAD_RIGHT)
	_check(int(pb.rows[pb.sel]["group"]) == 2, "højre springer ikke til næste type")
	await _key(JOY_BUTTON_DPAD_LEFT)
	_check(pb.sel == 0, "venstre springer ikke til typens første vare")
	await _key(JOY_BUTTON_Y)
	_check(Gm.active == 1 and shop.pad_cat() == "weapons", "Y skifter ikke karakter")
	await _trigger(JOY_AXIS_TRIGGER_RIGHT)
	await _shot("armor")
	await _trigger(JOY_AXIS_TRIGGER_LEFT)
	await _trigger(JOY_AXIS_TRIGGER_LEFT)
	_check(shop.pad_cat() == "all" and pb.rows.size() == all, "LT går ikke tilbage til alle")
	await _trigger(JOY_AXIS_TRIGGER_LEFT)
	_check(shop.pad_cat() == "other", "LT fra den første går ikke til den sidste")
	var last := "t%d" % (STOCK.size() - 1)
	# Buying the last item of a category goes back to everything.
	DBn.ITEMS[last]["level"] = 1   # level 0 never sells out
	Gm.store_stock[last]["u"] = 1
	await _key(JOY_BUTTON_A)
	_check(shop.pad_cat() == "all" and pb.rows.size() == all - 1, "tom kategori efter køb")
	if da:
		_check(load("res://scripts/lang.gd").msg(shop.pad_message()).begins_with("Plads 1 i tasken: "), "købsbeskeden er ikke på dansk")
	pb._set_cat("potions")
	await _wait(3)
	_check(pb.rows.size() == 3, "eliksirer")
	await _shot("potions")
	# The other tabs keep LT/RT for the character.
	await _key(JOY_BUTTON_RIGHT_SHOULDER)
	_check(main.current.pad_party.get_parent().get_child(0).modulate.a == 1.0, "LT i båndet er stadig skjult")
	_check(pb.cats.is_empty() and not pb.cat_row.visible, "Sell skal ikke have kategorier")
	await _trigger(JOY_AXIS_TRIGGER_RIGHT)
	_check(Gm.active == 0, "RT skifter ikke karakter under Sell")
	print("OK padshop" if ok else "FAIL padshop")
	quit()

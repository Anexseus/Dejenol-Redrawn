extends SceneTree
## Raceportrætter: numre, billeder, startportræt og vælgerens visninger.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var P = load("res://scripts/mordor_pics.gd")
	var D = load("res://scripts/display.gd")
	D.load_settings()
	D.own_pics = true
	_ok(P.PORTRAITS == 78, "24 + 54 portrætter")
	_ok(P.race_portrait("human", "f") == 25, "menneske, kvinde 1 = 25")
	_ok(P.race_portrait("r_human", "m") == 28, "r_-præfiks og mand 1 = 28")
	_ok(P.race_portrait("r_troll", "m", 2) == 78, "trold, mand 3 = 78")
	_ok(P.race_key("r_ukendt") == "human", "ukendt race bliver menneske")
	var missing := 0
	for n in range(P.RACE_FIRST, P.PORTRAITS + 1):
		var tex: Texture2D = P.portrait(n)
		if tex == null or tex.get_width() != 300:
			missing += 1
			print("  mangler/forkert: %d %s" % [n, P.portrait_name(n)])
	_ok(missing == 0, "alle 54 raceportrætter kan indlæses (300 px)")
	var img: Image = P.portrait(P.race_portrait("dwarf", "f")).get_image()
	_ok(img.get_pixel(0, 0).a < 0.05 and img.get_pixel(150, 299).a < 0.2, "gennemsigtig baggrund og fade i bunden")
	_ok(P.portrait_name(P.race_portrait("r_dwarf", "f", 1)).begins_with("Dwarf"), "navn: " + P.portrait_name(P.race_portrait("r_dwarf", "f", 1)))
	_ok(P.portrait_list().size() == 54, "med egne billeder kan kun raceportrætterne vælges")
	_ok(P.race_portraits("r_elf").size() == 6 and P.race_portraits("r_elf", "m") == [34, 35, 36], "racens 6 og kønnets 3")
	_ok(P.step_portrait(78, 1) == 25 and P.step_portrait(25, -1) == 78, "bladring går rundt")
	_ok(P.step_portrait(3, 1) == 25, "gammelt nummer bladrer til første raceportræt")
	_ok(P.default_portrait("f", "r_ogre") == P.race_portrait("ogre", "f"), "startportræt efter race og køn")
	_ok(P.portrait_of({"race": "r_gnome", "gender": "f", "portrait": 5}) == P.race_portrait("gnome", "f"), "gammel figur får racens portræt")
	_ok(P.portrait_of({"race": "r_gnome", "gender": "f", "portrait": 70}) == 70, "valgt raceportræt beholdes, også fra en anden race")
	_ok(P.portrait_of({"race": "r_osiri", "gender": "m"}) == P.race_portrait("osiri", "m"), "figur uden portræt")
	# Vælgeren: dropdowns for race og køn, fra start figurens egne.
	var PP = load("res://scripts/portrait_picker.gd")
	var picked := [0]
	var d = PP.open(root, 31, func(n: int): picked[0] = n, "r_gnome", "f")
	await process_frame
	_ok(d._buttons.size() == 3, "vælgeren viser først race og køn (3)")
	_ok(d._race_opt.selected == 4 and d._sex_opt.selected == 2, "dropdowns står på Gnome og Female")
	d._sex_opt.select(0)
	d._sex_opt.item_selected.emit(0)
	await process_frame
	_ok(d._buttons.size() == 6, "race Gnome, køn All viser 6")
	d._race_opt.select(0)
	d._race_opt.item_selected.emit(0)
	await process_frame
	_ok(d._buttons.size() == 54, "race All, køn All viser 54")
	d._sex_opt.select(1)
	d._sex_opt.item_selected.emit(1)
	await process_frame
	_ok(d._buttons.size() == 27, "race All, køn Male viser 27")
	(d._buttons[0] as Button).pressed.emit()
	_ok(picked[0] == 28, "klik vælger portrættet")
	var d2 = PP.open(root, 25, func(_n): pass)
	await process_frame
	_ok(d2._buttons.size() == 54 and d2._race_opt.selected == 0, "uden race vises alle")
	d2.close()
	_ok(P.filter_portraits("", "f").size() == 27, "filter: alle kvinder")
	# None
	_ok(P.portrait(0) == null, "None giver intet billede")
	_ok(P.portrait_of({"race": "r_elf", "gender": "f", "portrait": 0}) == 0, "None huskes")
	var d3 = PP.open(root, 25, func(n: int): picked[0] = n)
	await process_frame
	picked[0] = -1
	d3._pick(P.NO_PORTRAIT)
	_ok(picked[0] == 0, "None-knappen vælger 0")
	# Classic mode med Mordor II: kun dens 24. Kræver Mordor II's billeder (fx i en build-mappe).
	D.own_pics = false
	var was_modern: bool = D.modern
	D.modern = false
	if P.m2_state() != "":
		_ok(P.m2_mode(), "classic mode med Mordor II")
		_ok(P.portrait_list() == range(1, 25), "kun Mordor II's 24 kan vælges")
		_ok(P.default_portrait("f", "r_elf") == 1 and P.default_portrait("m", "r_elf") == 9, "startportræt 1/9")
		_ok(P.portrait_of({"race": "r_elf", "gender": "m", "portrait": 40}) == 9, "raceportræt vises som Mordor II's")
		_ok(P.portrait_of({"race": "r_elf", "gender": "m", "portrait": 12}) == 12, "Mordor II-portræt beholdes")
		var d4 = PP.open(root, 12, func(_n): pass, "r_elf", "m")
		await process_frame
		_ok(d4._buttons.size() == 16 and not d4._race_opt.visible, "vælgeren: 16 mænd, ingen race-dropdown")
		d4.close()
	else:
		print("(Mordor II's billeder findes ikke her; classic-delen springes over)")
	D.modern = was_modern
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

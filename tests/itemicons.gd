extends SceneTree
## Egne ikoner pr. genstand (own_art/icons/items): eget ikon fra ID-niveau 2, ellers typens ikon.
## Kun i Modern UI. Mana-drikke viser kun den blå flaske, når de er identificeret.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Dp = load("res://scripts/display.gd")
	var MP = load("res://scripts/mordor_pics.gd")
	Dp.load_settings()  # før testens egne valg, så en gemt indstilling ikke overskriver dem
	Dp.modern = true
	DBn.ITEMS["m12"] = {"name": "Testsværd", "itype": 3, "type": "weapon"}
	DBn.ITEMS["m171"] = {"name": "Testmana", "itype": 23, "type": "mana"}
	DBn.ITEMS["m99999"] = {"name": "Uden billede", "itype": 21, "type": "misc"}
	var ok := true
	var checks := [
		["m12", false, "res://own_art/icons/items/item_m12.png"],
		["m12", true, "res://own_art/icons/type_3.png"],
		["m12@3", false, "res://own_art/icons/items/item_m12.png"],
		["m171", false, "res://own_art/icons/items/item_m171.png"],
		["m171", true, "res://own_art/icons/type_23.png"],
		["m99999", false, "res://own_art/icons/type_21.png"],
	]
	for c in checks:
		var t = MP.item_icon(String(c[0]), bool(c[1]))
		var got: String = t.resource_path if t else "null"
		var good: bool = got == String(c[2])
		ok = ok and good
		print(c[0], " generic ", c[1], ": ", got, " ", "OK" if good else "FEJL (ventede " + String(c[2]) + ")")
	# Klassisk udseende (egne billeder): kun typeikonet.
	Dp.modern = false
	Dp.own_pics = true
	var tc = MP.item_icon("m12")
	var cl: bool = tc != null and tc.resource_path == "res://own_art/icons/type_3.png"
	ok = ok and cl
	print("klassisk m12: ", tc.resource_path if tc else "null", " ", "OK" if cl else "FEJL")
	# Alle 364 billeder kan indlæses.
	var n := 0
	for f in DirAccess.get_files_at("res://own_art/icons/items"):
		if f.ends_with(".png"):
			var tex = load("res://own_art/icons/items/" + f)
			if tex == null:
				ok = false; print("kan ikke indlæse ", f)
			else:
				n += 1
	print(n, " ikoner indlæst")
	print("RESULTAT ", "OK" if ok and n == 364 else "FEJL")
	quit(0 if ok and n == 364 else 1)

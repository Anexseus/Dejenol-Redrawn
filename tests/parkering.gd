extends SceneTree
## Characters made with Mordor data must not lose anything when they are read while Mordor data is not
## loaded (for example after "Use the game's own data"). They are parked untouched (Game.parked) and written
## back unchanged. The world with Mordor content does not get the game's own data on top either.
## Does not need the original data: the Mordor character is written by hand.
var fails := 0
const FILES := ["user://characters.json", "user://characters.json.bak", "user://dybet_world.json",
	"user://dybet_world.json.bak", "user://dybet_world_egne.json", "user://dybet_world_egne.json.bak"]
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
func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
func _disk(path: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if typeof(d) == TYPE_DICTIONARY else {}
func _run() -> void:
	var Gm = root.get_node("Game")
	var DBn = root.get_node("DB")
	_stash()
	DBn.use_base()
	var mora := {"name": "Mora", "race": "r_human", "guild": "g_nomad", "level": 5, "xp": 100,
		"alive": true, "hp": 20, "max_hp": 20, "mp": 0, "max_mp": 0, "str": 15, "int": 12, "wis": 12,
		"con": 14, "cha": 10, "dex": 13, "weapon": "m6", "bag": ["m1", "m2", "m3"],
		"bank_items": ["m4", "m5"], "bank_gold": 123456, "gold": 77, "guild_levels": {"g_nomad": 5},
		"chg": {"m1": [3]}, "idl": {"m1": [2]}}
	var stats := {"str": 15, "int": 12, "wis": 12, "con": 14, "cha": 10, "dex": 13}
	var basse: Dictionary = Gm.create_character("Basse", "human", "warrior", stats, "good")
	basse["bag"] = ["dagger"]
	_write(Gm.ROSTER_PATH, {"chars": {"Mora": mora, "Basse": basse}})
	# An older world without a mark, with Mordor items on the store's shelves.
	_write(Gm.WORLD_PATH, {"seed": 5, "day": 9, "stock": {"m1": {"u": 2}}})

	Gm.load_roster()
	_ok(Gm.parked.has("Mora") and not Gm.roster.has("Mora"), "Mordor-karakteren parkeres og kan ikke vælges")
	_ok(Gm.roster.has("Basse") and Gm.roster["Basse"]["bag"] == ["dagger"], "karakteren med spillets egne data læses som før")
	var twin: Dictionary = Gm.create_character("Mora", "human", "warrior", stats, "good")
	_ok(Gm.add_character(twin, "") != "", "en ny karakter kan ikke tage den parkeredes navn")
	# Two saves in a row: both the file and its .bak must still have everything.
	Gm.save_roster()
	Gm.save_roster()
	for path in [Gm.ROSTER_PATH, Gm.ROSTER_PATH + ".bak"]:
		var m: Dictionary = _disk(path).get("chars", {}).get("Mora", {})
		var tag := "filen" if path == Gm.ROSTER_PATH else ".bak"
		_ok(String(m.get("race", "")) == "r_human" and String(m.get("guild", "")) == "g_nomad", "%s: gilde og race er bevaret" % tag)
		_ok(str(m.get("bag", [])) == str(["m1", "m2", "m3"]) and str(m.get("bank_items", [])) == str(["m4", "m5"]), "%s: taske og bankboks er bevaret" % tag)
		_ok(String(m.get("weapon", "")) == "m6" and int(m.get("bank_gold", 0)) == 123456, "%s: våben og bankguld er bevaret" % tag)
		_ok(str(m.get("chg", {})) == str({"m1": [3.0]}) or str(m.get("chg", {})) == str({"m1": [3]}), "%s: ladningerne er bevaret" % tag)
	_ok(_disk(Gm.ROSTER_PATH).get("chars", {}).has("Basse"), "den anden karakter gemmes også")

	# The world: the Mordor world stays untouched, and the game's own data gets its own file.
	_ok(Gm.world_path() == Gm.WORLD_BASE_PATH, "spillets egne data bruger deres egen verdensfil")
	Gm.load_world()
	Gm.day = 2
	Gm.save_world()
	_ok(FileAccess.file_exists(Gm.WORLD_BASE_PATH), "den egne verden er gemt for sig")
	var w := _disk(Gm.WORLD_PATH)
	_ok(int(w.get("day", 0)) == 9 and w.get("stock", {}).has("m1"), "Mordor-verdenen er ikke rørt")

	# A player who has only used the game's own data keeps their world in the main file.
	_write(Gm.ROSTER_PATH, {"chars": {"Basse": basse}})
	_write(Gm.WORLD_PATH, {"seed": 5, "day": 3, "stock": {"dagger": {"u": 1}}})
	Gm.load_roster()
	_ok(Gm.parked.is_empty() and Gm.world_path() == Gm.WORLD_PATH, "uden Mordor-indhold bruges hovedverdenen som før")
	# A world saved by this version is marked.
	Gm.load_world()
	Gm.save_world()
	_ok(_disk(Gm.WORLD_PATH).has("mordor") and not bool(_disk(Gm.WORLD_PATH)["mordor"]), "verdenen mærkes med sit datasæt")
	_write(Gm.WORLD_PATH, {"mordor": true, "seed": 5, "day": 4})
	Gm.load_roster()
	_ok(Gm.world_path() == Gm.WORLD_BASE_PATH, "en mærket Mordor-verden bruges ikke med spillets egne data")
	_unstash()
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

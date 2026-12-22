extends SceneTree
## Livelier store: count changes on the shelves per homecoming with and without the option.
func _initialize() -> void:
	call_deferred("_run")
func _snap(Gm) -> Dictionary:
	var out := {}
	for k in Gm.store_stock:
		for a in Gm.store_stock[k]:
			out[k + a] = int(Gm.store_stock[k][a])
	return out
func _changes(a: Dictionary, b: Dictionary) -> Array:
	var added := 0
	var removed := 0
	for k in b:
		var d := int(b[k]) - int(a.get(k, 0))
		if d > 0: added += d
		elif d < 0: removed -= d
	return [added, removed]
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var MI = load("res://scripts/mordor_import.gd")
	var res: Dictionary = MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	a["deepest"] = 4
	Gm.roster = {"Ann": a}
	for id in DBn.ITEMS:
		Gm.stock_of(id)
	var trips := 200
	for busy in [false, true]:
		var add := 0
		var rem := 0
		for t in trips:
			var s0 := _snap(Gm)
			Gm.replenish_store(5)
			if busy:
				for i in 4:
					Gm.replenish_store(50, false)
			var ch := _changes(s0, _snap(Gm))
			add += ch[0]
			rem += ch[1]
		print("busy=", busy, " per trip: added %.2f removed %.2f" % [add / float(trips), rem / float(trips)])
	quit()

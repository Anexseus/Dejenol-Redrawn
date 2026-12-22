extends SceneTree
## Guild crests: never on the store's shelf, cannot be sold.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	Gm.store_stock = {}
	var on := 0
	var n := 0
	for id in DBn.ITEMS:
		if Gm.is_guild_item(id):
			n += 1
			var st: Dictionary = Gm.stock_of(id)
			on += int(st["u"]) + int(st["g"]) + int(st["n"]) + int(st["e"])
	print("mærker: ", n, " på hylden: ", on)
	var normal := 0
	for id in DBn.ITEMS:
		if not Gm.is_guild_item(id) and int(Gm.stock_of(id)["u"]) > 0:
			normal += 1
	print("andre ting på hylden (u): ", normal)
	Gm.store_put("m299")
	print("efter salg: ", Gm.stock_of("m299"))
	print("FÆRDIG")
	quit()

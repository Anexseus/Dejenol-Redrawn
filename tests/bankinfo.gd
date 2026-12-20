extends SceneTree
## Banken: ikon ved hver genstand (typeikon under ID-niveau 2) og en Info-knap, der viser
## genstandens info (samme visning som Info under Items).
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	Dp.modern = true
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}; Gm.active = 0
	var want := {"Tome of Might": 1, "Potion of Movement": 3, "Amulet of Ultravision": 2, "Steel Sword": 3}
	var ids := {}
	for k in DBn.ITEMS:
		var nm := String(DBn.ITEMS[k]["name"])
		if want.has(nm) and not ids.has(nm):
			ids[nm] = String(k)
	var ok := true
	for nm in want:
		a["bag"].append(ids[nm])
		Gm.set_id_level_at(a, a["bag"].size() - 1, int(want[nm]))
		Gm.move_item(a, "bag", a["bag"].size() - 1, a, "bank_items")
	a["bag"].append(ids["Steel Sword"])
	root.size = Vector2i(1280, 800)
	var scr = load("res://scripts/screens/bank.gd").new()
	root.add_child(scr)
	scr.size = Vector2(root.size)
	for f in 5:
		await process_frame
	var rows := []
	for n in scr.box.find_children("*", "HBoxContainer", true, false):
		var tr = null
		var info = null
		for ch in n.get_children():
			if ch is TextureRect: tr = ch
			if ch is Button and ch.text == "Info": info = ch
		if info != null:
			rows.append([tr, info])
	print("rækker med Info: ", rows.size())
	ok = ok and rows.size() == 5
	# Bankens første genstand (Tome of Might, niveau 1) skal have typeikonet; sværdet sit eget.
	var t0: Texture2D = rows[1][0].texture
	print("tome (niveau 1): ", t0.resource_path)
	ok = ok and t0.resource_path.ends_with("icons/type_25.png")
	var t3: Texture2D = rows[4][0].texture
	print("sværd (niveau 3): ", t3.resource_path)
	ok = ok and t3.resource_path.contains("icons/items/item_")
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/banklist.png")
	rows[4][1].pressed.emit()
	for f in 10:
		await process_frame
	var dlg: AcceptDialog = null
	for w in scr.find_children("*", "AcceptDialog", true, false):
		dlg = w
	print("info-vindue: ", dlg != null and dlg.visible, " titel ", dlg.title if dlg else "")
	ok = ok and dlg != null and dlg.visible
	var txt := ""
	if dlg:
		for l in dlg.find_children("*", "Label", true, false):
			txt += String(l.text) + " | "
	print("info: ", txt.substr(0, 300))
	ok = ok and txt.contains("Steel Sword")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/bankinfo.png")
	print("RESULTAT ", "OK" if ok else "FEJL")
	quit(0 if ok else 1)

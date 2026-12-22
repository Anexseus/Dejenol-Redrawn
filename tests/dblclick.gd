extends SceneTree
## Double-clicking equipment takes it off; the 23 level 1 monsters have their own figure.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var M = load("res://scripts/monster_sprites_3d.gd")
	var own := 0
	var l1 := 0
	var none := []
	for m in Gm.monster_table():
		if int(m.get("found0", 9)) == 1:
			l1 += 1
			var art: String = M.art_for(m)
			if art.begins_with("m"): own += 1
			if art == "": none.append(m["name"])
			if M.frames(art, "death").size() != 6 and art != "": print("forkert antal: ", m["name"])
	print("level 1: ", l1, " egen figur ", own, " uden figur ", none)
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}; Gm.active = 0
	var wid := ""
	for id in DBn.ITEMS:
		var it: Dictionary = DBn.ITEMS[id]
		if it.get("mordor", false) and String(it.get("type", "")) == "armor" and Gm.base_of(id) == id and Gm.usable_by(a, id):
			wid = id; break
	a["bag"].append(wid)
	print("tager på: ", Gm.equip_item(a, wid))
	Gm.goto("town", {})
	await _wait(10)
	var sh = main.current.sheets
	sh._set_otab("items")
	await _wait(3)
	var row := -1
	for i in sh.item_rows.size():
		if String(sh.item_rows[i]["kind"]) == "slot": row = i
	print("udstyr på række ", row, " taske ", a["bag"].size())
	sh.item_list.select(row)
	sh.item_list.item_activated.emit(row)
	await _wait(3)
	var still := false
	for s in DBn.SLOTS:
		if String(a.get(s, "")) == wid: still = true
	print("efter dobbeltklik: stadig på ", still, " taske ", a["bag"].size())
	# Drop asks first
	sh._set_otab("items"); await _wait(3)
	var brow := -1
	for i in sh.item_rows.size():
		if String(sh.item_rows[i]["kind"]) == "bag": brow = i
	sh.item_list.select(brow)
	var n0: int = a["bag"].size()
	sh._item_drop()
	await _wait(3)
	var dlg: ConfirmationDialog = null
	for n in root.find_children("*", "ConfirmationDialog", true, false):
		if n.visible: dlg = n
	print("drop-boks: ", dlg != null and dlg.title == "DROP ITEM", " tekst ", dlg.dialog_text.replace("\n", " ") if dlg else "", " taske ", a["bag"].size(), "/", n0)
	root.get_texture().get_image().save_png("/tmp/drop_confirm.png")
	dlg.canceled.emit(); await _wait(3)
	print("efter Cancel: taske ", a["bag"].size())
	sh.item_list.select(brow)
	sh._item_drop(); await _wait(3)
	for n in root.find_children("*", "ConfirmationDialog", true, false):
		if n.visible: dlg = n
	dlg.confirmed.emit(); await _wait(3)
	print("efter Drop: taske ", a["bag"].size())
	print("FÆRDIG")
	quit()

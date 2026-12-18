extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}; Gm.active = 0
	var rid := ""
	for k in DBn.ITEMS:
		if String(DBn.ITEMS[k]["name"]) == "Robe of Insight (e)": rid = String(k)
	print("rid ", rid, " base idl ", Gm.id_level(rid))
	a["bag"].append(rid)
	Gm.set_id_level_at(a, a["bag"].size() - 1, 3) if Gm.has_method("set_id_level_at") else null
	print("bag lbl ", Gm.item_label_at(a, a["bag"].size() - 1), " idl ", a.get("idl"))
	Gm.replace_item(a, a["bag"].size() - 1, "m123@g")
	print("realigned lbl ", Gm.item_label_at(a, a["bag"].size() - 1), " idl ", a.get("idl"))
	Gm.save_roster() if false else null
	var js = JSON.parse_string(JSON.stringify(a))
	a = js
	print("after json ", Gm.item_label_at(a, a["bag"].size() - 1), " idl ", a.get("idl"))
	Gm.move_item(a, "bag", a["bag"].size() - 1, a, "bank_items")
	print("bank lbl ", Gm.item_label_at(a, 0, "bank_items"), " bidl ", a.get("bidl"))
	Gm.move_item(a, "bank_items", 0, a, "bag")
	print("back lbl ", Gm.item_label_at(a, a["bag"].size() - 1), " idl ", a.get("idl"))
	quit()

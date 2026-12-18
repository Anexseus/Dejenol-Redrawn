extends SceneTree
## Et monster med egen mappe (m<ref>) bruger den; andre af samme type bruger typens figur.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var M = load("res://scripts/monster_sprites_3d.gd")
	for nm in ["Orc", "Kobold", "Giant Spider"]:
		for m in DBn.MONSTER_LIST:
			if String(m["name"]) == nm:
				print(nm, " ref ", m.get("ref"), " -> ", M.art_for(m), " (", M.frames(M.art_for(m), "attack").size(), " angrebsbilleder)")
	quit()

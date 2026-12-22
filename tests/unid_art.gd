extends SceneTree
## Unrecognised monsters show the type's figure, recognised ones their own.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	var MS = load("res://scripts/monster_sprites_3d.gd")
	var n := 0
	for t in Gm.monster_table():
		var m: Dictionary = t.duplicate()
		var own: String = MS.art_for(m)
		if not own.begins_with("m"): continue
		m["shown"] = "Somebody Else"
		var un: String = MS.art_for(m)
		m["shown"] = m["name"]; m["fogged"] = true
		var fog: String = MS.art_for(m)
		if n < 6: print(t["name"], " own=", own, " unid=", un, " fog=", fog)
		n += 1
	print("FÆRDIG")
	quit()

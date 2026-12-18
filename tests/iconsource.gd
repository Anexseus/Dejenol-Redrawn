extends SceneTree
## Mordor II-ikoner og -portrætter kun i klassisk udseende; Modern UI bruger altid own_art/icons.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var DBn = root.get_node("DB")
	var Dp = load("res://scripts/display.gd")
	var MP = load("res://scripts/mordor_pics.gd")
	var MI = load("res://scripts/mordor_import.gd")
	if DirAccess.dir_exists_absolute("/mnt/user-data/uploads/Mordor/mordor/DATA"):
		DBn.apply_mordor(MI.import_folder("/mnt/user-data/uploads/Mordor/mordor")["data"])
	var id := String(DBn.ITEMS.keys()[1])
	Dp.own_pics = false
	print("m2_state ", MP.m2_state())
	for m in [true, false]:
		Dp.modern = m
		var t = MP.item_icon(id)
		print("modern ", m, ": ", t.resource_path if t else "null", " own ", t != null and t.resource_path.begins_with("res://own_art"))
		var pt = MP.portrait(3)
		print("  portrait: ", pt.resource_path if pt else "null", " own ", pt != null and pt.resource_path.begins_with("res://own_art"))
	quit()

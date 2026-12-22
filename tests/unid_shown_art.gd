extends SceneTree
## A monster the party mistakes for another shows the picture of what the party thinks it is,
## not the type picture (an Animal mistaken for a Giant Raven used to show the bear).
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var DBn = root.get_node("DB")
	var MS = load("res://scripts/monster_sprites_3d.gd")
	var ok := true
	DBn.MONSTER_LIST = [
		{"name": "Black Bear", "ref": 153, "mtype": 7},
		{"name": "Giant Raven", "ref": 168, "mtype": 7},
		{"name": "Nameless Beast", "ref": 9999, "mtype": 7},
	]
	var bear: Dictionary = DBn.MONSTER_LIST[0].duplicate()
	bear["shown"] = "Giant Raven"
	var got: String = MS.art_for(bear)
	if got != "m168":
		print("FAIL bear seen as Giant Raven shows ", got, " (want m168)")
		ok = false
	# Seen as a monster without its own picture whose name does not fit the type picture: none.
	bear["shown"] = "Nameless Beast"
	got = MS.art_for(bear)
	if got != "":
		print("FAIL bear seen as Nameless Beast shows ", got, " (want none)")
		ok = false
	# In fog the type picture is still used.
	bear["shown"] = "Animal"
	bear["fogged"] = true
	got = MS.art_for(bear)
	var want := "t7" if not MS.frames("t7", "idle").is_empty() else ""
	if got != want:
		print("FAIL fogged bear shows ", got, " (want ", want, ")")
		ok = false
	print("OK unid_shown_art" if ok else "FAIL unid_shown_art")
	quit()

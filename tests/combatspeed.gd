extends SceneTree
## Combat speed: the setting is saved and gives shorter rounds.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var D = load("res://scripts/display.gd")
	D.load_settings()
	var was: float = D.combat_speed
	D.set_combat_speed(2.0)
	_ok(is_equal_approx(D.combat_round_time(1.0), 0.5), "dobbelt fart = halvt sekund pr. runde")
	var txt := FileAccess.get_file_as_string("user://display.json")
	_ok(txt.contains("\"combat_speed\":2"), "gemmes i display.json")
	D.set_combat_speed(9.0)
	_ok(is_equal_approx(D.combat_speed, 3.0), "højst tre gange så hurtigt")
	var row: Control = D.combat_speed_row()
	_ok(row.get_child_count() == 2, "vælger til Options")
	row.free()
	D.set_combat_speed(was)
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

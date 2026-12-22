extends SceneTree
## Saving: temporary file + .bak, and a broken saved file is read from the backup.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var Gm = root.get_node("Game")
	var p := "user://savebak_test.json"
	for x in [p, p + ".bak", p + ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(x))
	Gm._write_json(p, {"n": 1})
	_ok(int(Gm._read_json(p).get("n", 0)) == 1, "første gemning læses")
	_ok(not FileAccess.file_exists(p + ".tmp"), "ingen midlertidig fil bagefter")
	Gm._write_json(p, {"n": 2})
	_ok(int(Gm._parse_json_file(p + ".bak").get("n", 0)) == 1, "den forrige ligger i .bak")
	_ok(int(Gm._read_json(p).get("n", 0)) == 2, "den nye læses")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{\"n\": 3, \"halv")
	f.close()
	_ok(int(Gm._read_json(p).get("n", 0)) == 1, "ødelagt fil: backuppen bruges")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_ok(int(Gm._read_json(p).get("n", 0)) == 1, "manglende fil: backuppen bruges")
	print("logfil: ", ProjectSettings.get_setting("debug/file_logging/enable_file_logging"))
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

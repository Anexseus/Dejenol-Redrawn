extends SceneTree
## Mordor data directly from the installer (Tarma InstallMate: LZMA stream); compare with the known files.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var SE = load("res://scripts/setup_extract.gd")
	for pair in [["/mnt/user-data/uploads/Downloads/MordorDemoSetup.exe", "/mnt/project-files/builds/mordor-demo/DATA"],
			["/mnt/user-data/uploads/Downloads/MordorSetup2026.exe", "/mnt/user-data/uploads/Mordor/mordor/DATA"]]:
		var t := Time.get_ticks_msec()
		var dest := "/tmp/se_" + String(pair[0]).get_file().get_basename()
		var r: Dictionary = SE.extract(pair[0], dest)
		print(String(pair[0]).get_file(), " ok ", r["ok"], " ", r["msg"], " files ", r["files"], " ", Time.get_ticks_msec() - t, " ms")
		for f in DirAccess.get_files_at(pair[1]):
			var a := FileAccess.get_file_as_bytes(String(pair[1]).path_join(f))
			var p := dest.path_join("DATA").path_join(f)
			var b := FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()
			print("  ", f, " same ", a == b)
	var t2 := Time.get_ticks_msec()
	var r2: Dictionary = SE.extract("/mnt/user-data/uploads/Downloads/MordorIISetup.exe", "/tmp/se_m2", Callable(), ["MGRAPH32.DLL"])
	print("Mordor II ok ", r2["ok"], " files ", r2["files"], " ", Time.get_ticks_msec() - t2, " ms same ",
		FileAccess.get_file_as_bytes("/tmp/se_m2/MGRAPH32.DLL") == FileAccess.get_file_as_bytes("/tmp/MGRAPH32.DLL"))
	print("not setup: ", SE.is_setup("/mnt/user-data/uploads/Downloads/M1B039-M1.zip"))
	quit()

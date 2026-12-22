extends SceneTree
## Update from GitHub: version comparison, choice of file, unpacking the exe from the zip,
## and that Options and the update window can be shown.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _run() -> void:
	var U = load("res://scripts/updater.gd")
	_ok(U.is_newer("v0.2.1", "0.2.0"), "0.2.1 > 0.2.0")
	_ok(U.is_newer("v0.10.0", "0.9.9"), "0.10.0 > 0.9.9")
	_ok(not U.is_newer("v0.2.0", "0.2.0"), "samme version er ikke nyere")
	_ok(not U.is_newer("v0.1.0", "0.2.0"), "0.1.0 < 0.2.0")
	_ok(U.is_newer("v1.0", "0.9.0"), "v1.0 > 0.9.0")
	_ok(U.is_newer("v0.3.0-beta", "0.2.0"), "suffiks ignoreres")
	U.platform_override = "Windows"
	var a: Dictionary = U.pick_asset([{"name": "Mordor-android.apk"}, {"name": "Mordor.zip", "browser_download_url": "z"}])
	_ok(String(a.get("name", "")) == "Mordor.zip", "zip vælges")
	a = U.pick_asset([{"name": "Mordor.zip"}, {"name": "Mordor.exe"}])
	_ok(String(a.get("name", "")) == "Mordor.exe", "exe foretrækkes")
	_ok(U.pick_asset([{"name": "src.tar.gz"}]).is_empty(), "ingen windows-fil")
	var rel := [{"name": "Mordor.zip"}, {"name": "Mordor-linux.zip"}, {"name": "Mordor-android.apk"}]
	_ok(String(U.pick_asset(rel).get("name", "")) == "Mordor.zip", "windows vælger Mordor.zip")
	U.platform_override = "Linux"
	_ok(String(U.pick_asset(rel).get("name", "")) == "Mordor-linux.zip", "linux vælger Mordor-linux.zip")
	_ok(U.pick_asset([{"name": "Mordor.exe"}, {"name": "Mordor.zip"}]).is_empty(), "linux tager ikke windows-filer")
	# The small "-update" zips are preferred, whatever the order.
	var split := [{"name": "Mordor-linux.zip"}, {"name": "Mordor.zip"}, {"name": "Mordor-update.zip"}, {"name": "Mordor-linux-update.zip"}]
	for k in 2:
		U.platform_override = "Linux"
		_ok(String(U.pick_asset(split).get("name", "")) == "Mordor-linux-update.zip", "linux takes the small zip")
		U.platform_override = "Windows"
		_ok(String(U.pick_asset(split).get("name", "")) == "Mordor-update.zip", "windows takes the small zip")
		split.reverse()
	U.platform_override = ""
	# Unpacking: zip with a folder and an exe, as in the release.
	var tmp := OS.get_temp_dir().path_join("updtest")
	DirAccess.make_dir_recursive_absolute(tmp)
	var zp := tmp.path_join("Mordor.zip")
	var zw := ZIPPacker.new()
	zw.open(zp)
	zw.start_file("Mordor/LAES-MIG.txt")
	zw.write_file("hej".to_utf8_buffer())
	zw.close_file()
	var big := PackedByteArray()
	big.resize(2 * 1024 * 1024)
	big[0] = 77
	big[1] = 90
	zw.start_file("Mordor/Mordor.exe")
	zw.write_file(big)
	zw.close_file()
	zw.close()
	var u = U.new()
	root.add_child(u)
	await _wait(1)
	# The self-test is run here with Godot itself and this project: main.gd must answer with code 42.
	U.selftest_cmd = [OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://"), U.SELFTEST_ARG]
	_ok(U.selftest("") == "", "selvtest: spillet svarer med kode 42")
	var bash := tmp.path_join("fail.sh")
	var fs := FileAccess.open(bash, FileAccess.WRITE)
	fs.store_string("#!/bin/sh\nexit 3\n")
	fs.close()
	OS.execute("chmod", ["+x", bash])
	U.selftest_cmd = [bash]
	_ok(U.selftest("") != "", "selvtest: forkert kode afvises")
	U.selftest_cmd = [OS.get_executable_path(), "--headless", "--path", ProjectSettings.globalize_path("res://"), U.SELFTEST_ARG]
	# Check of the downloaded file: size and SHA-256.
	var vf := tmp.path_join("dl.bin")
	var fw := FileAccess.open(vf, FileAccess.WRITE)
	fw.store_string("hello")
	fw.close()
	var sha := "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824"
	_ok(U.file_sha256(vf) == sha, "sha256 regnes rigtigt")
	_ok(U.verify_download(vf, 5, sha) == "", "rigtig størrelse og sha godkendes")
	_ok(U.verify_download(vf, 6, "") != "", "forkert størrelse afvises")
	_ok(U.verify_download(vf, 5, "00" + sha.substr(2)) != "", "forkert sha afvises")
	_ok(U.can_write_dir(tmp), "kan skrive i mappen")
	_ok(not U.can_write_dir("/proc/1"), "kan ikke skrive i en låst mappe")
	# Swap: exe -> exe.old, new -> exe.
	var fake := tmp.path_join("Mordor.exe")
	for pair in [[fake, "old"], [U.new_exe_path(fake), "new"]]:
		var fx := FileAccess.open(pair[0], FileAccess.WRITE)
		fx.store_string(pair[1])
		fx.close()
	_ok(U.new_exe_path(fake).ends_with("Mordor.new.exe"), "ny exe hedder Mordor.new.exe")
	U.exe_override = fake
	_ok(U.swap_in(fake, U.new_exe_path(fake)) == "", "exe'erne byttes")
	_ok(FileAccess.get_file_as_string(fake) == "new" and FileAccess.get_file_as_string(fake + ".old") == "old", "ny er på plads, gammel gemt som .old")
	_ok(U.swap_in(fake, tmp.path_join("findes-ikke.exe")) != "" and FileAccess.get_file_as_string(fake) == "new", "mangler den nye, bliver den gamle stående")
	U.exe_override = ""
	var r: Dictionary = u._prepare(zp)
	_ok(bool(r["ok"]), "exe pakket ud af zip: " + str(r))
	if r["ok"]:
		var got := FileAccess.get_file_as_bytes(String(r["path"]))
		_ok(got.size() == big.size() and got[0] == 77 and got[1] == 90, "indholdet er rigtigt")
		DirAccess.remove_absolute(String(r["path"]))
	_ok(not FileAccess.file_exists(zp), "den hentede zip er slettet")
	# Linux: Mordor.x86_64 is unpacked from Mordor-linux.zip and may be run afterwards.
	var lzp := tmp.path_join("Mordor-linux.zip")
	var lz := ZIPPacker.new()
	lz.open(lzp)
	lz.start_file("Mordor.x86_64")
	lz.write_file(big)
	lz.close_file()
	lz.close()
	var lfile := tmp.path_join("lx/Mordor.x86_64")
	DirAccess.make_dir_recursive_absolute(lfile.get_base_dir())
	var lr: Dictionary = u._unpack(lzp, lfile, U.new_exe_path(lfile))
	_ok(bool(lr["ok"]) and String(lr["path"]).ends_with("Mordor.new.x86_64"), "linux-fil pakket ud: " + str(lr))
	if lr["ok"]:
		_ok(FileAccess.get_unix_permissions(String(lr["path"])) & 0x49 != 0, "linux-filen må køres")
		DirAccess.remove_absolute(String(lr["path"]))
	# Answer from GitHub (as in the real release v0.1.0).
	var body := JSON.stringify({"tag_name": "v9.0.0", "name": "Dejenol Redrawn", "body": "Notes",
		"html_url": "https://github.com/x", "assets": [{"name": "Mordor.zip", "size": 415458121,
		"browser_download_url": "https://github.com/a/Mordor.zip"}]}).to_utf8_buffer()
	var got_info: Array = []
	u.checked.connect(func(i): got_info.append(i))
	U.platform_override = "Windows"
	u._on_checked(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), body)
	U.platform_override = ""
	_ok(got_info.size() == 1 and bool(got_info[0]["newer"]) and String(got_info[0]["url"]).ends_with("Mordor.zip"), "svar fra GitHub læses")
	u._on_checked(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())
	_ok(not bool(got_info[1]["ok"]) and String(got_info[1]["msg"]) != "", "ingen forbindelse giver besked")
	# The title screen: Options with the update group and the update window.
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(10)
	var t = main.get_child(main.get_child_count() - 1)
	t._show_options()
	await _wait(3)
	_ok(t.upd_status != null and t.upd_status.text != "", "Options viser opdateringsstatus: " + t.upd_status.text)
	U.last_info = got_info[0]
	t._update_upd_status()
	_ok(t.upd_btn.text.begins_with("Upd") or t.upd_btn.text.begins_with("Opd"), "knappen bliver til Update…")
	t._show_update(got_info[0])
	await _wait(3)
	_ok(t.dlg_name != "", "opdateringsvinduet åbner: " + t.dlg_name)
	t._show_update_notice(got_info[0])
	_ok(t.upd_notice != null, "knap om ny version")
	t._close()
	await _wait(2)
	# Live check against GitHub (skipped if there is no network).
	var live = U.new()
	root.add_child(live)
	await _wait(1)
	var live_info: Array = []
	live.checked.connect(func(i): live_info.append(i))
	live.check()
	for i in 600:
		if not live_info.is_empty():
			break
		await _wait(1)
	if not live_info.is_empty():
		print("live: ", live_info[0]["msg"], " tag=", live_info[0]["tag"], " asset=", live_info[0]["asset"])
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

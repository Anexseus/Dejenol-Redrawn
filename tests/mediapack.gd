extends SceneTree
## The separate media pack: finding it, code pack before media pack, cleaning up old packs, and the
## download screen (against a small local web server).
var fails := 0
var srv := TCPServer.new()
var body := PackedByteArray()
var conns: Array = []

func _initialize() -> void:
	call_deferred("_run")

func _wait(n: int) -> void:
	for i in n:
		await process_frame

func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _pack(path: String, files: Dictionary) -> void:
	var pk := PCKPacker.new()
	pk.pck_start(path)
	for k in files:
		var src := path + "." + String(k).get_file()
		_write(src, files[k])
		pk.add_file(k, src)
	pk.flush()

## Answers every request with `body`.
func _serve() -> void:
	while srv.is_connection_available():
		conns.append(srv.take_connection())
	for c in conns.duplicate():
		c.poll()
		if c.get_available_bytes() > 0:
			c.get_data(c.get_available_bytes())
			c.put_data(("HTTP/1.1 200 OK\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % body.size()).to_utf8_buffer())
			c.put_data(body)
			conns.erase(c)

func _until(cond: Callable) -> bool:
	for i in 1200:
		_serve()
		if cond.call():
			return true
		await process_frame
	return false

func _run() -> void:
	var M = load("res://scripts/media_pack.gd")
	var tmp := OS.get_temp_dir().path_join("mediatest")
	DirAccess.make_dir_recursive_absolute(tmp.path_join("game/test"))
	for f in DirAccess.get_files_at(tmp):
		DirAccess.remove_absolute(tmp.path_join(f))
	_ok(not root.get_node("Media").missing(), "nothing is missing when everything is in the build")
	# Finding the pack: next to the exe or one folder up, and only with the right size.
	_write(tmp.path_join("game/mordor-media-3.pck"), "12345")
	var dirs := [tmp.path_join("game/test"), tmp.path_join("game")]
	_ok(M.find(dirs, "mordor-media-3.pck", 5) == tmp.path_join("game/mordor-media-3.pck"), "pack found one folder up")
	_ok(M.find(dirs, "mordor-media-3.pck", 6) == "", "wrong size is not used")
	_ok(M.find(dirs, "mordor-media-4.pck", 5) == "", "another number is not used")
	# Cleaning up: older packs and unfinished downloads go, newer packs and other files stay.
	var cl := tmp.path_join("clean")
	DirAccess.make_dir_recursive_absolute(cl)
	for n in ["mordor-media-2.pck", "mordor-media-3.pck", "mordor-media-10.pck", "mordor-media-3.pck.part", "Mordor.exe"]:
		_write(cl.path_join(n), "x")
	M.remove_old(cl, 3)
	var left := Array(DirAccess.get_files_at(cl))
	left.sort()
	_ok(left == ["Mordor.exe", "mordor-media-10.pck", "mordor-media-3.pck"], "old packs removed: " + str(left))
	# The download screen: a damaged file is refused, then the right one is mounted.
	var made := tmp.path_join("made.pck")
	_pack(made, {"res://mediatest_new.txt": "from the pack", "res://project.godot": "must not win"})
	var good := FileAccess.get_file_as_bytes(made)
	var before := FileAccess.get_file_as_string("res://project.godot")
	srv.listen(0, "127.0.0.1")
	var m = M.new()
	m.info = {"id": 999, "file": "mordor-media-999.pck", "size": good.size(),
		"sha256": load("res://scripts/updater.gd").file_sha256(made),
		"url": "http://127.0.0.1:%d/x.pck" % srv.get_local_port()}
	root.add_child(m)
	_ok(m.missing(), "missing before the download")
	body = good.duplicate()
	body[body.size() - 1] = body[body.size() - 1] ^ 0xFF
	var s = load("res://scripts/media_screen.gd").new(m)
	var finished: Array = []
	s.done.connect(func(): finished.append(true))
	root.add_child(s)
	await _until(func(): return s._retry.visible)
	_ok(s._retry.visible and finished.is_empty() and m.missing(), "damaged file refused: " + s._msg.text)
	body = good
	s._retry.pressed.emit()
	await _until(func(): return not finished.is_empty())
	_ok(not finished.is_empty() and not m.missing(), "downloaded and mounted")
	_ok(FileAccess.get_file_as_string("res://mediatest_new.txt") == "from the pack", "files from the pack can be read")
	_ok(FileAccess.get_file_as_string("res://project.godot") == before, "the game's own files win over the pack")
	DirAccess.remove_absolute(m._target)
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

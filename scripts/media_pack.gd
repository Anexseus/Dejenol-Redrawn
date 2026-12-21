extends Node
## Autoload "Media" (first in the list): mounts the big media pack (pictures and soundfont), which
## lies in its own file next to the exe, so that updates and test builds only need the small one.
##
## The build puts res://media_pack.json in the game (addons/media_split, tools/build_packs.sh):
##   {"id": 1, "file": "mordor-media-1.pck", "size": ..., "sha256": "...", "url": "..."}
## Without that file everything is already inside the build (editor, Android).
##
## Files in the code pack always win over the media pack, so a new or changed picture can travel
## with the code until a new media pack is made.
##
## If the pack is missing (first start after an update from a version with one big exe, or only the
## exe was copied), main.gd downloads it with fetch() before the title screen.

signal progress(done: int, total: int)
signal fetched(ok: bool, msg: String)

const INFO_PATH := "res://media_pack.json"

var info: Dictionary = {}
var mounted := false

var _http: HTTPRequest
var _timer: Timer
var _thread: Thread
var _target := ""


func _init() -> void:
	if FileAccess.file_exists(INFO_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(INFO_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			info = d
	mount()


## Is a media pack needed that has not been found?
func missing() -> bool:
	return not info.is_empty() and not mounted


func file_name() -> String:
	return String(info.get("file", ""))


func size() -> int:
	return int(info.get("size", 0))


## Where the pack may lie: next to the exe, one folder up (test builds in a subfolder of the game
## folder), or in the user folder (when the game folder is read-only).
static func folders() -> Array:
	var exe_dir := OS.get_executable_path().get_base_dir()
	return [exe_dir, exe_dir.get_base_dir(), ProjectSettings.globalize_path("user://")]


## The path of the right pack in one of the folders, or "". The size is checked at every start, the
## checksum only after a download.
static func find(dirs: Array, name: String, want_size: int) -> String:
	if name == "":
		return ""
	for d in dirs:
		var p := String(d).path_join(name)
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f != null and (want_size <= 0 or f.get_length() == want_size):
			return p
	return ""


func mount() -> bool:
	if info.is_empty() or mounted:
		return mounted
	var p := find(folders(), file_name(), size())
	if p != "":
		mounted = ProjectSettings.load_resource_pack(p, false)
	return mounted


## Delete older media packs and unfinished downloads next to the exe. Only when the right one is in
## use. Newer packs are left alone: they may belong to a test build in the same folder.
func cleanup() -> void:
	if not mounted:
		return
	for d in [folders()[0], folders()[2]]:
		remove_old(d, int(info.get("id", 0)))


static func remove_old(dir: String, id: int) -> void:
	for f in DirAccess.get_files_at(dir):
		if not f.begins_with("mordor-media-"):
			continue
		var n := f.trim_prefix("mordor-media-")
		var num := n.get_slice(".", 0)
		var old := n.ends_with(".pck") and num.is_valid_int() and int(num) < id
		if old or n.ends_with(".pck.part"):
			DirAccess.remove_absolute(dir.path_join(f))


# --- Download -------------------------------------------------------------------

## Download the pack, check it and mount it. Answers with fetched(ok, msg).
func fetch() -> void:
	var dir := String(folders()[0])
	if not Updater.can_write_dir(dir):
		dir = String(folders()[2])
	_target = dir.path_join(file_name())
	if _http == null:
		_http = HTTPRequest.new()
		_http.use_threads = true
		_http.download_chunk_size = 262144
		_http.timeout = 0.0   # big file: no overall time limit
		_http.request_completed.connect(_on_downloaded)
		add_child(_http)
		_timer = Timer.new()
		_timer.wait_time = 0.25
		_timer.timeout.connect(func(): progress.emit(_http.get_downloaded_bytes(), size()))
		add_child(_timer)
	_http.download_file = _target + ".part"
	var err := _http.request(String(info.get("url", "")), PackedStringArray(["User-Agent: DejenolRedrawn-Updater/" + Updater.VERSION]))
	if err != OK:
		fetched.emit(false, Updater._t("Could not start the download.", "Kunne ikke starte overførslen."))
		return
	_timer.start()


func cancel() -> void:
	if _http != null:
		_http.cancel_request()
		_timer.stop()
	# While the checksum is being calculated the file is complete; leave it to finish.
	if _thread == null and _target != "":
		DirAccess.remove_absolute(_target + ".part")


func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	_timer.stop()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		DirAccess.remove_absolute(_target + ".part")
		fetched.emit(false, Updater._t("The download failed (%d/%d). Check your internet connection and try again.",
			"Overførslen mislykkedes (%d/%d). Tjek din internetforbindelse, og prøv igen.") % [result, code])
		return
	progress.emit(size(), size())
	# The checksum of almost 500 MB takes a moment, so it runs in a thread.
	_thread = Thread.new()
	_thread.start(func():
		var why := Updater.verify_download(_target + ".part", size(), String(info.get("sha256", "")))
		call_deferred("_verified", why))


func _verified(why: String) -> void:
	_thread.wait_to_finish()
	_thread = null
	if why == "":
		if FileAccess.file_exists(_target):
			DirAccess.remove_absolute(_target)   # wrong size, otherwise it would have been used
		if not Updater.rename_retry(_target + ".part", _target) or not mount():
			why = Updater._t("The picture pack could not be opened.", "Billedpakken kunne ikke åbnes.")
	else:
		DirAccess.remove_absolute(_target + ".part")
	fetched.emit(why == "", why)


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()

class_name Updater
extends Node
## Opdatering fra GitHub: spørger GitHub om den nyeste release af Dejenol Redrawn,
## henter zip-filen (eller exe'en), pakker Mordor.exe ud og bytter den ud med den kørende.
##
## Windows tillader ikke, at man overskriver en exe, der kører, men den må gerne omdøbes.
## Derfor: Mordor.exe -> Mordor.exe.old, den nye -> Mordor.exe, start den nye og luk.
## Ved næste start slettes Mordor.exe.old (cleanup()).
##
## VERSION skal passe med tagget på den release, exe'en lægges op i (v0.2.0 -> "0.2.0").

const VERSION := "0.2.0"
const REPO := "Anexseus/Dejenol-Redrawn"
const API_LATEST := "https://api.github.com/repos/" + REPO + "/releases/latest"
const RELEASES_PAGE := "https://github.com/" + REPO + "/releases/latest"
const DOWNLOAD := "user://update_download"

signal checked(info: Dictionary)
signal progress(done: int, total: int)
signal finished(ok: bool, msg: String)

## Resultatet af det seneste tjek i denne kørsel ({} = ikke tjekket endnu).
static var last_info: Dictionary = {}

var _http: HTTPRequest
var _timer: Timer
var _thread: Thread
var _asset_name := ""


static func _t(en: String, da: String) -> String:
	return da if Lang.lang() == "da" else en


## Kan spillet selv skifte sin exe ud? Kun den eksporterede Windows-udgave.
static func can_self_update() -> bool:
	return OS.get_name() == "Windows" and OS.has_feature("template") and not OS.has_feature("editor")


## "v0.10.2" -> [0, 10, 2]. Alt andet end tal ignoreres.
static func parse_version(s: String) -> Array:
	var out: Array = []
	var clean := s.strip_edges().trim_prefix("v").trim_prefix("V")
	for part in clean.split("."):
		var digits := ""
		for ch in part:
			if ch >= "0" and ch <= "9":
				digits += ch
			else:
				break
		out.append(int(digits) if digits != "" else 0)
	while out.size() < 3:
		out.append(0)
	return out


## Er versionen i tagget nyere end den, der kører?
static func is_newer(tag: String, current: String = VERSION) -> bool:
	var a := parse_version(tag)
	var b := parse_version(current)
	for i in max(a.size(), b.size()):
		var x: int = a[i] if i < a.size() else 0
		var y: int = b[i] if i < b.size() else 0
		if x != y:
			return x > y
	return false


## Vælg filen fra releasen: helst en .exe, ellers en .zip til Windows.
static func pick_asset(assets: Array) -> Dictionary:
	var zip_pick: Dictionary = {}
	for a in assets:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var n := String(a.get("name", "")).to_lower()
		if n.ends_with(".exe"):
			return a
		if n.ends_with(".zip") and zip_pick.is_empty() and not ("android" in n or "linux" in n):
			zip_pick = a
	return zip_pick


## Slet den gamle exe fra sidste opdatering og den hentede fil.
static func cleanup() -> void:
	if OS.get_name() != "Windows" or not OS.has_feature("template"):
		return
	var old := OS.get_executable_path() + ".old"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	for p in [DOWNLOAD + ".zip", DOWNLOAD + ".exe"]:
		var g := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(g):
			DirAccess.remove_absolute(g)


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_chunk_size = 262144
	_http.timeout = 30.0
	add_child(_http)
	_timer = Timer.new()
	_timer.wait_time = 0.25
	_timer.timeout.connect(_tick)
	add_child(_timer)


func _exit_tree() -> void:
	if _http != null:
		_http.cancel_request()
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func _headers() -> PackedStringArray:
	return PackedStringArray(["User-Agent: DejenolRedrawn-Updater/" + VERSION,
		"Accept: application/vnd.github+json"])


# --- Tjek ---------------------------------------------------------------------

## Spørg GitHub om den nyeste release. Svarer med checked(info), hvor info har
## ok, newer, tag, name, notes, page, url, size og msg.
func check() -> void:
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	_disconnect_all()
	_http.download_file = ""
	_http.request_completed.connect(_on_checked)
	var err := _http.request(API_LATEST, _headers())
	if err != OK:
		_on_checked(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func _on_checked(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_disconnect_all()
	var info := {"ok": false, "newer": false, "tag": "", "name": "", "notes": "",
		"page": RELEASES_PAGE, "url": "", "size": 0, "asset": "", "msg": ""}
	if result != HTTPRequest.RESULT_SUCCESS:
		info["msg"] = _t("Could not reach GitHub. Check your internet connection.",
			"Kunne ikke få forbindelse til GitHub. Tjek din internetforbindelse.")
	elif code == 404:
		info["msg"] = _t("No release found on GitHub yet.", "Der er ingen release på GitHub endnu.")
	elif code != 200:
		info["msg"] = _t("GitHub answered with error %d. Try again later.",
			"GitHub svarede med fejl %d. Prøv igen senere.") % code
	else:
		var d = JSON.parse_string(body.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			info["msg"] = _t("Could not read the answer from GitHub.", "Kunne ikke læse svaret fra GitHub.")
		else:
			info["ok"] = true
			info["tag"] = String(d.get("tag_name", ""))
			info["name"] = String(d.get("name", "")) if d.get("name") != null else ""
			info["notes"] = String(d.get("body", "")) if d.get("body") != null else ""
			info["page"] = String(d.get("html_url", RELEASES_PAGE))
			var assets = d.get("assets", [])
			var a := pick_asset(assets if typeof(assets) == TYPE_ARRAY else [])
			info["url"] = String(a.get("browser_download_url", ""))
			info["size"] = int(a.get("size", 0))
			info["asset"] = String(a.get("name", ""))
			info["newer"] = is_newer(String(info["tag"]))
			if info["newer"]:
				info["msg"] = _t("Version %s is available (you have %s).",
					"Version %s er klar (du har %s).") % [String(info["tag"]).trim_prefix("v"), VERSION]
			else:
				info["msg"] = _t("You have the newest version (%s).",
					"Du har den nyeste version (%s).") % VERSION
	last_info = info
	checked.emit(info)


# --- Hent og installér --------------------------------------------------------

## Hent filen fra info["url"], pak den ud og skift exe'en ud. Svarer med finished(ok, msg);
## ved succes startes den nye udgave, og spillet lukkes.
func install(info: Dictionary) -> void:
	if not can_self_update():
		finished.emit(false, _t("This version cannot update itself. Download the new version from GitHub.",
			"Denne udgave kan ikke opdatere sig selv. Hent den nye version på GitHub."))
		return
	var url := String(info.get("url", ""))
	if url == "":
		finished.emit(false, _t("The release on GitHub has no Windows file.",
			"Releasen på GitHub har ingen Windows-fil."))
		return
	_asset_name = String(info.get("asset", "")).to_lower()
	var target := DOWNLOAD + (".exe" if _asset_name.ends_with(".exe") else ".zip")
	_disconnect_all()
	_http.download_file = target
	_http.timeout = 0.0   # store filer: ingen samlet tidsgrænse
	_http.request_completed.connect(_on_downloaded.bind(target))
	var err := _http.request(url, PackedStringArray(["User-Agent: DejenolRedrawn-Updater/" + VERSION]))
	if err != OK:
		_http.timeout = 30.0
		finished.emit(false, _t("Could not start the download.", "Kunne ikke starte overførslen."))
		return
	_timer.start()


func cancel() -> void:
	_http.cancel_request()
	_timer.stop()
	_http.timeout = 30.0
	_disconnect_all()


func _tick() -> void:
	progress.emit(_http.get_downloaded_bytes(), _http.get_body_size())


func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray, target: String) -> void:
	_timer.stop()
	_http.timeout = 30.0
	_disconnect_all()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		finished.emit(false, _t("The download failed (%d/%d). Try again.",
			"Overførslen mislykkedes (%d/%d). Prøv igen.") % [result, code])
		return
	progress.emit(_http.get_body_size(), _http.get_body_size())
	# Udpakning af en exe på ~500 MB tager et øjeblik, så det sker i en tråd.
	_thread = Thread.new()
	_thread.start(func():
		var r := _prepare(ProjectSettings.globalize_path(target))
		call_deferred("_prepared", r))


## Læg den nye exe ved siden af den gamle som Mordor.exe.new. Returnerer {ok, msg, path}.
func _prepare(file: String) -> Dictionary:
	var exe := OS.get_executable_path()
	var new_path := exe + ".new"
	if file.to_lower().ends_with(".exe"):
		var e := DirAccess.copy_absolute(file, new_path)
		DirAccess.remove_absolute(file)
		if e != OK:
			return {"ok": false, "msg": _write_error(exe)}
		return {"ok": true, "path": new_path}
	var zr := ZIPReader.new()
	if zr.open(file) != OK:
		return {"ok": false, "msg": _t("The downloaded file is not a valid zip.", "Den hentede fil er ikke en gyldig zip.")}
	var inner := ""
	var want := exe.get_file().to_lower()
	for f in zr.get_files():
		var n := f.get_file().to_lower()
		if n == want:
			inner = f
			break
		if n.ends_with(".exe") and inner == "":
			inner = f
	if inner == "":
		zr.close()
		return {"ok": false, "msg": _t("There is no exe in the zip from GitHub.", "Der er ingen exe i zip-filen fra GitHub.")}
	var data := zr.read_file(inner)
	zr.close()
	DirAccess.remove_absolute(file)
	if data.size() < 1024 * 1024:
		return {"ok": false, "msg": _t("The exe in the zip looks broken.", "Exe'en i zip-filen ser forkert ud.")}
	var out := FileAccess.open(new_path, FileAccess.WRITE)
	if out == null:
		return {"ok": false, "msg": _write_error(exe)}
	out.store_buffer(data)
	out.close()
	return {"ok": true, "path": new_path}


func _write_error(exe: String) -> String:
	return _t("Could not write to the game folder (%s). Move the game to a folder you can write to, e.g. C:\\Games.",
		"Kunne ikke skrive i spilmappen (%s). Flyt spillet til en mappe, du kan skrive i, fx C:\\Games.") % exe.get_base_dir()


func _prepared(r: Dictionary) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if not r["ok"]:
		finished.emit(false, String(r["msg"]))
		return
	var exe := OS.get_executable_path()
	var old := exe + ".old"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	if DirAccess.rename_absolute(exe, old) != OK:
		DirAccess.remove_absolute(String(r["path"]))
		finished.emit(false, _write_error(exe))
		return
	if DirAccess.rename_absolute(String(r["path"]), exe) != OK:
		DirAccess.rename_absolute(old, exe)   # læg den gamle tilbage
		DirAccess.remove_absolute(String(r["path"]))
		finished.emit(false, _write_error(exe))
		return
	finished.emit(true, _t("Updated. The game restarts…", "Opdateret. Spillet starter igen…"))
	OS.create_process(exe, OS.get_cmdline_args())
	get_tree().quit()


func _disconnect_all() -> void:
	for c in _http.request_completed.get_connections():
		_http.request_completed.disconnect(c["callable"])

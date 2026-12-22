class_name Updater
extends Node
## Opdatering fra GitHub: spørger GitHub om den nyeste release af Dejenol Redrawn,
## henter zip-filen (eller exe'en), pakker Mordor.exe ud og bytter den ud med den kørende.
## På Linux hentes Mordor-linux.zip, og Mordor.x86_64 byttes ud på samme måde.
##
## The release has two zips per platform: Mordor.zip (exe + media pack, for new players) and the
## small Mordor-update.zip (only the exe), which is preferred here. If the new exe needs another
## media pack, it downloads that itself at its first start (scripts/media_pack.gd).
##
## Windows tillader ikke, at man overskriver en exe, der kører, men den må gerne omdøbes.
## Derfor: Mordor.exe -> Mordor.exe.old, den nye -> Mordor.exe, start den nye og luk.
## Ved næste start slettes Mordor.exe.old (cleanup()).
##
## Sikkerhed: før noget skiftes ud, tjekkes det, at spilmappen kan skrives i, at den hentede fil
## har den størrelse og SHA-256, som GitHub oplyser, og at den nye exe kan starte
## (`--updater-selftest`, som main.gd svarer på med kode 42). Fejler noget, bliver den gamle exe
## stående urørt. Går omdøbningen galt halvvejs, lægges den gamle tilbage.
##
## VERSION skal passe med tagget på den release, exe'en lægges op i (v0.2.0 -> "0.2.0").

const VERSION := "0.3.11"
const REPO := "Anexseus/Dejenol-Redrawn"
const API_LATEST := "https://api.github.com/repos/" + REPO + "/releases/latest"
const RELEASES_PAGE := "https://github.com/" + REPO + "/releases/latest"
const DOWNLOAD := "user://update_download"
## Den nye exe skal svare med denne kode på --updater-selftest (se main.gd).
const SELFTEST_ARG := "--updater-selftest"
const SELFTEST_CODE := 42
const SELFTEST_SECS := 90

signal checked(info: Dictionary)
signal progress(done: int, total: int)
signal finished(ok: bool, msg: String)

## Resultatet af det seneste tjek i denne kørsel ({} = ikke tjekket endnu).
static var last_info: Dictionary = {}

var _http: HTTPRequest
var _timer: Timer
var _thread: Thread
var _asset_name := ""
var _want_size := 0
var _want_sha := ""

## Til tests: en anden "exe" end den, der kører, og en anden kommando til selvtesten.
static var exe_override := ""
static var selftest_cmd: Array = []
## Til tests: lad som om spillet kører på denne platform ("Windows" eller "Linux").
static var platform_override := ""


static func exe_path() -> String:
	return exe_override if exe_override != "" else OS.get_executable_path()


static func _t(en: String, da: String) -> String:
	return da if Lang.lang() == "da" else en


static func platform() -> String:
	return platform_override if platform_override != "" else OS.get_name()


static func is_linux() -> bool:
	return platform() == "Linux"


## Kan spillet selv skifte sin exe ud? Kun den eksporterede Windows- og Linux-udgave.
static func can_self_update() -> bool:
	return platform() in ["Windows", "Linux"] and OS.has_feature("template") and not OS.has_feature("editor") \
		and not is_test_build()


## Test builds are a bare engine exe with the game in a .pck of the same name next to it. Replacing
## that exe with a release would hide every later test pack.
static func is_test_build() -> bool:
	return FileAccess.file_exists(exe_path().get_basename() + ".pck")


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


## Vælg filen fra releasen. Windows: helst en .exe, ellers en .zip til Windows.
## Linux: zip-filen med "linux" i navnet. The small "-update" zip goes before the full one.
static func pick_asset(assets: Array) -> Dictionary:
	var zip_pick: Dictionary = {}
	for a in assets:
		if typeof(a) != TYPE_DICTIONARY:
			continue
		var n := String(a.get("name", "")).to_lower()
		if n.ends_with(".exe") and not is_linux():
			return a
		if not n.ends_with(".zip") or "android" in n or ("linux" in n) != is_linux():
			continue
		if zip_pick.is_empty() or ("-update" in n and not "-update" in String(zip_pick["name"]).to_lower()):
			zip_pick = a
	return zip_pick


## Slet den gamle exe fra sidste opdatering og den hentede fil.
static func cleanup() -> void:
	if not platform() in ["Windows", "Linux"] or not OS.has_feature("template"):
		return
	var exe := exe_path()
	for p in [exe + ".old", new_exe_path(exe)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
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
			# GitHub giver "sha256:<hex>" for hver fil (findes ikke på meget gamle releases).
			var dg = a.get("digest", "")
			info["sha256"] = String(dg).trim_prefix("sha256:").to_lower() if dg != null and String(dg).begins_with("sha256:") else ""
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
		finished.emit(false, _t("The release on GitHub has no file for this system.",
			"Releasen på GitHub har ingen fil til dette system."))
		return
	_asset_name = String(info.get("asset", "")).to_lower()
	_want_size = int(info.get("size", 0))
	_want_sha = String(info.get("sha256", ""))
	# Kan vi overhovedet skrive i spilmappen? Hellere vide det, før der hentes 400 MB.
	if not can_write_dir(exe_path().get_base_dir()):
		finished.emit(false, _write_error(exe_path()))
		return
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


## Mordor.exe -> Mordor.new.exe (endelsen .exe, så Windows vil starte den til selvtesten).
static func new_exe_path(exe: String) -> String:
	return exe.get_basename() + ".new." + exe.get_extension() if exe.get_extension() != "" else exe + ".new"


## Kan der oprettes en fil i mappen?
static func can_write_dir(dir: String) -> bool:
	var probe := dir.path_join(".mordor_write_test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_8(1)
	f.close()
	DirAccess.remove_absolute(probe)
	return true


## SHA-256 af en fil som hex (i bidder, så en stor fil ikke skal ligge i hukommelsen).
static func file_sha256(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	while f.get_position() < f.get_length():
		ctx.update(f.get_buffer(1 << 20))
	f.close()
	return ctx.finish().hex_encode()


## Er den hentede fil hel? Størrelse og SHA-256 sammenlignes med GitHubs oplysninger.
static func verify_download(file: String, want_size: int, want_sha: String) -> String:
	if not FileAccess.file_exists(file):
		return _t("The downloaded file is missing.", "Den hentede fil mangler.")
	var f := FileAccess.open(file, FileAccess.READ)
	var got := f.get_length() if f != null else -1
	if f != null:
		f.close()
	if want_size > 0 and got != want_size:
		return _t("The download is incomplete (%d of %d bytes). Try again.",
			"Overførslen er ufuldstændig (%d af %d bytes). Prøv igen.") % [got, want_size]
	if want_sha != "" and file_sha256(file) != want_sha:
		return _t("The downloaded file is damaged (checksum does not match). Try again.",
			"Den hentede fil er beskadiget (tjeksummen passer ikke). Prøv igen.")
	return ""


## Start den nye exe med --updater-selftest og vent på svaret. "" = den virker.
static func selftest(path: String) -> String:
	var cmd: Array = selftest_cmd if not selftest_cmd.is_empty() else [path, "--headless", SELFTEST_ARG]
	var args := PackedStringArray()
	for i in range(1, cmd.size()):
		args.append(String(cmd[i]))
	var pid := OS.create_process(String(cmd[0]), args)
	if pid <= 0:
		return _t("The new version could not be started. Nothing was changed.",
			"Den nye version kunne ikke startes. Intet er ændret.")
	var waited := 0
	while OS.is_process_running(pid) and waited < SELFTEST_SECS * 1000:
		OS.delay_msec(100)
		waited += 100
	if OS.is_process_running(pid):
		OS.kill(pid)
		return _t("The new version did not answer. Nothing was changed.",
			"Den nye version svarede ikke. Intet er ændret.")
	var code := OS.get_process_exit_code(pid)
	if code != SELFTEST_CODE:
		return _t("The new version failed its start test (code %d). Nothing was changed.",
			"Den nye version bestod ikke starttesten (kode %d). Intet er ændret.") % code
	return ""


## Omdøb, med et par forsøg (antivirus kan holde en ny exe låst et øjeblik).
static func rename_retry(from: String, to: String) -> bool:
	for i in 10:
		if DirAccess.rename_absolute(from, to) == OK:
			return true
		OS.delay_msec(300)
	return false


## Læg den nye exe ved siden af den gamle som Mordor.new.exe og test den. Returnerer {ok, msg, path}.
func _prepare(file: String) -> Dictionary:
	var exe := exe_path()
	var new_path := new_exe_path(exe)
	var bad := verify_download(file, _want_size, _want_sha)
	if bad != "":
		DirAccess.remove_absolute(file)
		return {"ok": false, "msg": bad}
	var r := _unpack(file, exe, new_path)
	if not r["ok"]:
		return r
	var why := selftest(new_path)
	if why != "":
		DirAccess.remove_absolute(new_path)
		return {"ok": false, "msg": why}
	return r


func _unpack(file: String, exe: String, new_path: String) -> Dictionary:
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
		if (n.ends_with(".exe") or n.ends_with(".x86_64")) and inner == "":
			inner = f
	if inner == "":
		zr.close()
		return {"ok": false, "msg": _t("There is no game file in the zip from GitHub.", "Der er ingen spilfil i zip-filen fra GitHub.")}
	var data := zr.read_file(inner)
	zr.close()
	DirAccess.remove_absolute(file)
	if data.size() < 1024 * 1024:
		return {"ok": false, "msg": _t("The exe in the zip looks broken.", "Exe'en i zip-filen ser forkert ud.")}
	var out := FileAccess.open(new_path, FileAccess.WRITE)
	if out == null:
		return {"ok": false, "msg": _write_error(exe)}
	out.store_buffer(data)
	var short := out.get_length() != data.size()
	out.close()
	if short:
		DirAccess.remove_absolute(new_path)
		return {"ok": false, "msg": _write_error(exe)}
	if OS.get_name() != "Windows":
		# Zip-filer gemmer ikke, at filen må køres: sæt rwxr-xr-x, ellers kan den ikke starte.
		FileAccess.set_unix_permissions(new_path, 0x1ED)  # 0755
	return {"ok": true, "path": new_path}


static func _write_error(exe: String) -> String:
	if is_linux():
		return _t("Could not write to the game folder (%s). Move the game to a folder you can write to, e.g. your home folder.",
			"Kunne ikke skrive i spilmappen (%s). Flyt spillet til en mappe, du kan skrive i, fx din hjemmemappe.") % exe.get_base_dir()
	return _t("Could not write to the game folder (%s). Move the game to a folder you can write to, e.g. C:\\Games.",
		"Kunne ikke skrive i spilmappen (%s). Flyt spillet til en mappe, du kan skrive i, fx C:\\Games.") % exe.get_base_dir()


func _prepared(r: Dictionary) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if not r["ok"]:
		finished.emit(false, String(r["msg"]))
		return
	var res := swap_in(exe_path(), String(r["path"]))
	if res != "":
		finished.emit(false, res)
		return
	finished.emit(true, _t("Updated. The game restarts…", "Opdateret. Spillet starter igen…"))
	if exe_override == "":
		get_tree().quit()


## Byt exe'erne: exe -> exe.old, ny -> exe, og start den nye. Går noget galt, lægges den gamle
## tilbage. "" = det lykkedes.
static func swap_in(exe: String, new_path: String) -> String:
	var old := exe + ".old"
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	if not rename_retry(exe, old):
		DirAccess.remove_absolute(new_path)
		return _write_error(exe)
	if not rename_retry(new_path, exe):
		rename_retry(old, exe)   # læg den gamle tilbage
		DirAccess.remove_absolute(new_path)
		return _write_error(exe)
	if exe_override != "":
		return ""   # test: start ikke noget
	if OS.create_process(exe, OS.get_cmdline_args()) <= 0:
		# Den nye ville ikke starte: læg den gamle tilbage, så spillet stadig kan startes.
		DirAccess.rename_absolute(exe, new_path)
		DirAccess.rename_absolute(old, exe)
		DirAccess.remove_absolute(new_path)
		return _t("The new version could not be started, so the old one was put back.",
			"Den nye version kunne ikke startes, så den gamle er lagt tilbage.")
	return ""


func _disconnect_all() -> void:
	for c in _http.request_completed.get_connections():
		_http.request_completed.disconnect(c["callable"])

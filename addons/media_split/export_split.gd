@tool
extends EditorExportPlugin
## Decides which files go into which pack. Without MORDOR_PACK everything is exported as usual
## (Android, and exports from the editor).
##
## MORDOR_PACK=media  only the files in MEDIA_DIRS; their checksums are written to
##                    MORDOR_MEDIA_MANIFEST.
## MORDOR_PACK=code   everything except the media files that are unchanged since the media pack
##                    (same checksum in MORDOR_MEDIA_MANIFEST). New and changed pictures therefore
##                    travel with the code, and the big media pack can stay the same for many
##                    releases. MORDOR_MEDIA_INFO (JSON) is added as res://media_pack.json, which
##                    tells the game which media pack it needs (scripts/media_pack.gd).

const MEDIA_DIRS := ["res://own_art/", "res://soundfont/"]
const INFO_PATH := "res://media_pack.json"

var _mode := ""
var _manifest_path := ""
var _manifest := {}   # res path -> checksum
var _kept := 0
var _kept_bytes := 0


func _get_name() -> String:
	return "MediaSplit"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_mode = OS.get_environment("MORDOR_PACK")
	_manifest_path = OS.get_environment("MORDOR_MEDIA_MANIFEST")
	_manifest = {}
	_kept = 0
	_kept_bytes = 0
	if _mode != "code":
		return
	for line in FileAccess.get_file_as_string(_manifest_path).split("\n", false):
		var p := line.split("  ", true, 1)
		if p.size() == 2:
			_manifest[p[1]] = p[0]
	if _manifest.is_empty():
		push_error("MediaSplit: no manifest at '%s'" % _manifest_path)
	add_file(INFO_PATH, FileAccess.get_file_as_bytes(OS.get_environment("MORDOR_MEDIA_INFO")), false)


func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if _mode == "":
		return
	var media := _is_media(path)
	if _mode == "media":
		if media:
			_manifest[path] = _checksum(path)
		else:
			skip()
	elif media:
		if _manifest.get(path, "") == _checksum(path):
			skip()
		else:
			_kept += 1
			_kept_bytes += FileAccess.get_file_as_bytes(path).size()


func _export_end() -> void:
	if _mode == "media":
		var paths := _manifest.keys()
		paths.sort()
		var f := FileAccess.open(_manifest_path, FileAccess.WRITE)
		for p in paths:
			f.store_line("%s  %s" % [_manifest[p], p])
		f.close()
		print("MediaSplit: %d files in the media pack" % paths.size())
	elif _mode == "code":
		print("MediaSplit: %d new or changed media files in the code pack (%.1f MB)" % [_kept, _kept_bytes / 1048576.0])
	_mode = ""


static func _is_media(path: String) -> bool:
	for d in MEDIA_DIRS:
		if path.begins_with(d):
			return true
	return false


## The file itself plus its import settings.
static func _checksum(path: String) -> String:
	var imp := path + ".import"
	return FileAccess.get_md5(path) + (FileAccess.get_md5(imp) if FileAccess.file_exists(imp) else "")

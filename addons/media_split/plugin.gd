@tool
extends EditorPlugin
## Splits the export into a code pack and a media pack. Controlled by tools/build_packs.sh.

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = preload("res://addons/media_split/export_split.gd").new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null

class_name MediaScreen
extends CenterContainer
## Shown before the title screen when the media pack is missing: downloads it with a progress bar.
## "Play Without Pictures" goes on at once; the game asks again at the next start.
## Emits done when the game can go on.

signal done

var _bar: ProgressBar
var _msg: Label
var _retry: Button
var _skip: Button
var _media: Node


func _init(media: Node) -> void:
	_media = media


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	box.add_child(_label("Dejenol Redrawn", 26, Color(0.9, 0.78, 0.45)))
	box.add_child(_label(Updater._t(
		"The game's pictures are in a file of their own (%d MB). It is downloaded once, so later updates are much smaller.",
		"Spillets billeder ligger i en fil for sig (%d MB). Den hentes én gang, så senere opdateringer bliver meget mindre.")
		% (int(_media.call("size")) / 1048576), 17, Color(0.85, 0.85, 0.9)))
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(620, 24)
	box.add_child(_bar)
	_msg = _label("", 15, Color(0.7, 0.7, 0.75))
	box.add_child(_msg)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_retry = Button.new()
	_retry.text = Updater._t("Try Again", "Prøv igen")
	_retry.pressed.connect(_start)
	row.add_child(_retry)
	_skip = Button.new()
	_skip.text = Updater._t("Play Without Pictures", "Spil uden billeder")
	_skip.pressed.connect(_on_skip)
	row.add_child(_skip)
	_media.connect("progress", _on_progress)
	_media.connect("fetched", _on_fetched)
	_start()


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


func _start() -> void:
	_retry.visible = false
	_bar.visible = true
	_bar.value = 0
	_msg.text = Updater._t("Downloading…", "Henter…")
	_skip.grab_focus()
	_media.call("fetch")


func _on_progress(got: int, total: int) -> void:
	if total <= 0:
		return
	_bar.value = 100.0 * got / total
	if got >= total:
		_msg.text = Updater._t("Checking the file…", "Tjekker filen…")
	else:
		_msg.text = Updater._t("Downloading… %d / %d MB", "Henter… %d / %d MB") % [got / 1048576, total / 1048576]


func _on_fetched(ok: bool, msg: String) -> void:
	if ok:
		_finish()
		return
	_msg.text = msg
	_bar.visible = false
	_retry.visible = true
	_retry.grab_focus()


func _on_skip() -> void:
	_media.call("cancel")
	_finish()


func _finish() -> void:
	_media.disconnect("progress", _on_progress)
	_media.disconnect("fetched", _on_fetched)
	done.emit()

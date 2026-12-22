class_name BaseScreen
extends Control
## Shared layout for the town's buildings: a window on the desktop with the building's
## picture, gold, a message line, content and a button back to town.

var content: VBoxContainer
var gold_label: Label
var msg_label: Label
var win: PanelContainer


func build(title: String, subtitle: String, pic: String = "") -> void:
	add_child(UI.desktop())
	win = UI.window(title)
	UI.place(win, 0.06, 0.04, 0.94, 0.96)
	add_child(win)
	var outer := UI.vbox(8)
	UI.window_body(win).add_child(outer)

	var head := UI.hbox(12)
	outer.add_child(head)
	var tex := MordorPics.ui_texture(pic) if pic != "" else null
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(120, 87)
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		head.add_child(tr)
	var tbox := UI.vbox(2)
	head.add_child(UI.expand(tbox))
	tbox.add_child(UI.label(title, 24, UI.GOLD))
	tbox.add_child(UI.wrap_label(subtitle, 14, UI.DIM))
	gold_label = UI.label("", 18, UI.TEXT)
	head.add_child(gold_label)
	head.add_child(UI.access(UI.button(Lang.t("Forlad"), func(): Game.goto("town", {})), "x"))

	msg_label = UI.label("", 15, UI.GOOD)
	outer.add_child(msg_label)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(UI.expand(scroll))
	content = UI.vbox(8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	update_gold()


func update_gold() -> void:
	gold_label.text = Lang.t("Guld: %s   Bank: %s") % [Game.fmt(Game.gold), Game.fmt(Game.bank_gold)]


func say(text: String, good: bool = true) -> void:
	msg_label.text = text
	msg_label.add_theme_color_override("font_color", UI.GOOD if good else UI.BAD)

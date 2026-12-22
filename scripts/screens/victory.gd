extends Control

const TownView := preload("res://scripts/town_view.gd")


func _ready() -> void:
	var bg: Control = TownView.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := UI.panel()
	center.add_child(p)
	var box := UI.vbox(14)
	box.custom_minimum_size.x = 520
	p.add_child(box)
	box.add_child(UI.label(Lang.t("Dybets Herre er besejret!"), 38, UI.GOLD))
	box.add_child(UI.wrap_label(
		Lang.t("Gruppen vender hjem som helte. Byens klokker ringer hele natten. ")
		+ Lang.t("Dybet er stadig fuldt af monstre og skatte, hvis I vil fortsætte eventyret."), 18))
	box.add_child(UI.button(Lang.t("Vend hjem til byen"), _home))


func _home() -> void:
	Game.depth = 0
	# The party comes home from the dungeon: the rest (and its aging), the store's new goods and a carried body
	# to the morgue are included, as when you walk up the stairs.
	Game.goto("town", {"msg": Lang.t("Hele byen fejrer jeres sejr!"), "from_dungeon": true})

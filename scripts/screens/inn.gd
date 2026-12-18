extends BaseScreen
## Hvil: fuld LP og MP for levende medlemmer.

const PRICE_PER := 5

var box: VBoxContainer


func _ready() -> void:
	build(Lang.t("Kroen Den Glade Ged"), Lang.t("Varm suppe, blødt halm og en god nats søvn."))
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(p)
	box = UI.vbox(8)
	p.add_child(box)
	_refresh()


func _cost() -> int:
	return PRICE_PER * Game.alive_members().size()


func _refresh() -> void:
	update_gold()
	UI.clear(box)
	box.add_child(UI.label(Lang.t("En nat koster %s guld pr. levende gæst.") % Game.fmt(PRICE_PER), 18))
	for c in Game.party:
		var st := Lang.t("Død – besøg Templet") if not c["alive"] else Lang.t("LP %d/%d   MP %d/%d") % [
			c["hp"], c["max_hp"], c["mp"], Game.max_mp_total(c)]
		box.add_child(UI.label("%s: %s" % [c["name"], st], 17, UI.hp_color(c)))
	var b := UI.button(Lang.t("Hvil natten (%s guld)") % Game.fmt(_cost()), _rest)
	b.disabled = Game.alive_members().is_empty() or Game.purse < _cost()
	box.add_child(b)


func _rest() -> void:
	if Game.purse < _cost():
		say(Lang.t("Du har ikke råd."), false)
		return
	Game.pay(Game.active_char(), _cost())
	for c in Game.alive_members():
		c["hp"] = c["max_hp"]
		c["mp"] = Game.max_mp_total(c)
	Game.turn += 120
	Sound.play("HELLO")
	say(Lang.t("Gruppen vågner udhvilet."))
	_refresh()
	Game.save_game()

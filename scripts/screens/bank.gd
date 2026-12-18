extends BaseScreen
## Banken: sæt guld og genstande i sikkerhed, så de ikke går tabt i dybet.

var box: VBoxContainer
var amount: LineEdit


func _ready() -> void:
	build("Bank", Lang.t("Guld og genstande i banken er sikre, også hvis gruppen falder i dybet."), "bank")
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(p)
	box = UI.vbox(8)
	p.add_child(box)
	_refresh()


func _refresh() -> void:
	update_gold()
	UI.clear(box)
	box.add_child(UI.label(Lang.t("Kontostatus"), 20, UI.GOLD))
	box.add_child(UI.label(Lang.t("Du bærer %s guld. I banken står %s guld og %d genstande.") % [
		Game.fmt(Game.gold), Game.fmt(Game.bank_gold), Game.bank_items.size()], 16))
	var row := UI.hbox(6)
	box.add_child(row)
	amount = LineEdit.new()
	amount.placeholder_text = Lang.t("Beløb")
	amount.custom_minimum_size.x = 140
	row.add_child(amount)
	row.add_child(UI.button(Lang.t("Indsæt"), _deposit))
	row.add_child(UI.button(Lang.t("Indsæt alt"), func():
		Game.bank_gold += Game.gold
		Game.gold = 0
		_done(Lang.t("Alt dit guld er sat i banken."))))
	row.add_child(UI.button(Lang.t("Hæv"), _withdraw))
	row.add_child(UI.button(Lang.t("Hæv alt"), func():
		Game.gold += Game.bank_gold
		Game.bank_gold = 0
		_done(Lang.t("Du hæver alt dit guld."))))

	# Party Options som i originalen (FRMCITYB.BAS:38-59); kun når man er flere i gruppen.
	box.add_child(UI.label("Party Options", 18, UI.GOLD))
	var prow := UI.hbox(6)
	box.add_child(prow)
	var alone := Game.party.size() < 2
	for b in [["Pool & Deposit", "o", _pool_deposit], ["Party Deposit", "p", _party_deposit],
			["Party Pool & Deposit", "d", _party_pool_deposit]]:
		var btn := UI.access(UI.button(b[0], b[2]), b[1])
		btn.disabled = alone
		prow.add_child(btn)
	box.add_child(HSeparator.new())
	box.add_child(UI.label(Lang.t("Indsæt genstande fra tasken"), 18, UI.GOLD))
	if Game.bag.is_empty():
		box.add_child(UI.label(Lang.t("Tasken er tom."), 14, UI.DIM))
	for i in Game.bag.size():
		var id: String = Game.bag[i]
		var line := UI.hbox(6)
		box.add_child(line)
		line.add_child(UI.expand(UI.label(Game.item_label_at(Game.active_char(), i, "bag"), 15)))
		line.add_child(UI.button(Lang.t("Indsæt"), _store_item.bind(i)))

	box.add_child(HSeparator.new())
	box.add_child(UI.label(Lang.t("Genstande i banken"), 18, UI.GOLD))
	if Game.bank_items.is_empty():
		box.add_child(UI.label(Lang.t("Ingen."), 14, UI.DIM))
	for i in Game.bank_items.size():
		var id: String = Game.bank_items[i]
		var line := UI.hbox(6)
		box.add_child(line)
		line.add_child(UI.expand(UI.label(Game.item_label_at(Game.active_char(), i, "bank_items"), 15)))
		line.add_child(UI.button(Lang.t("Hæv"), _take_item.bind(i)))


func _value() -> int:
	return maxi(0, int(amount.text.strip_edges()))


## Pool & Deposit: hele gruppens guld på hånden ind på din konto.
func _pool_deposit() -> void:
	var me := Game.active_char()
	for m in Game.party:
		me["bank_gold"] = int(me["bank_gold"]) + int(m["gold"])
		m["gold"] = 0
	_done(Lang.t("Gruppens guld er sat ind på %ss konto.") % me["name"])


## Party Deposit: hver sætter sit eget guld ind på sin egen konto.
func _party_deposit() -> void:
	for m in Game.party:
		m["bank_gold"] = int(m["bank_gold"]) + int(m["gold"])
		m["gold"] = 0
	_done(Lang.t("Alle har sat deres guld i banken."))


## Party Pool & Deposit: alle de andres guld, både på hånden og i banken, og dit eget på
## hånden, ind på din konto.
func _party_pool_deposit() -> void:
	var me := Game.active_char()
	for m in Game.party:
		if m == me:
			continue
		me["bank_gold"] = int(me["bank_gold"]) + int(m["bank_gold"]) + int(m["gold"])
		m["bank_gold"] = 0
		m["gold"] = 0
	me["bank_gold"] = int(me["bank_gold"]) + int(me["gold"])
	me["gold"] = 0
	_done(Lang.t("Hele gruppens guld står nu på %ss konto.") % me["name"])


func _deposit() -> void:
	var v := mini(_value(), Game.gold)
	Game.gold -= v
	Game.bank_gold += v
	_done(Lang.t("Du indsætter %s guld.") % Game.fmt(v))


func _withdraw() -> void:
	var v := mini(_value(), Game.bank_gold)
	Game.bank_gold -= v
	Game.gold += v
	_done(Lang.t("Du hæver %s guld.") % Game.fmt(v))


func _store_item(i: int) -> void:
	if i < Game.bag.size():
		Game.move_item(Game.active_char(), "bag", i, Game.active_char(), "bank_items")
		_done(Lang.t("Genstanden er lagt i banken."))


func _take_item(i: int) -> void:
	if i < Game.bank_items.size():
		if Game.pack_full(Game.active_char()):
			say("%s has no free slots!" % Game.active_char()["name"], false)
			return
		Game.move_item(Game.active_char(), "bank_items", i, Game.active_char(), "bag")
		_done(Lang.t("Du tager genstanden med."))


func _done(text: String) -> void:
	say(text)
	_refresh()
	Game.save_game()

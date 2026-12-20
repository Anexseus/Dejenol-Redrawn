extends BaseScreen
## Banken: sæt guld og genstande i sikkerhed, så de ikke går tabt i dybet.

var box: VBoxContainer
var amount: LineEdit
var sheets: Sheets
var _quiet := false


func _ready() -> void:
	build("Bank", Lang.t("Guld og genstande i banken er sikre, også hvis gruppen falder i dybet."), "bank")
	# Som i butikken: karaktervinduet til venstre (Info vises under Misc). Tasken (Objects &
	# Spells) er ikke med, for man indsætter direkte fra banklisten.
	sheets = Sheets.new()
	sheets.say_fn = say
	add_child(sheets)
	sheets.build()
	UI.place(sheets.char_win, 0.0, 0.0, 0.30, 0.75)
	add_child(sheets.char_win)
	add_child(sheets.obj_win)
	sheets.obj_win.visible = false
	# Ændres noget i karaktervinduet (fx tasken), bygges banken om; men ikke når man blot
	# viser Info, så listen ikke hopper til toppen.
	sheets.changed_fn = func():
		if not _quiet:
			_refresh()
	UI.place(win, 0.32, 0.04, 0.98, 0.96)
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(p)
	box = UI.vbox(8)
	p.add_child(box)
	_refresh()


func _refresh() -> void:
	update_gold()
	if sheets:
		sheets.refresh()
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
		var line := _item_row(i, "bag")
		line.add_child(UI.button(Lang.t("Indsæt"), _store_item.bind(i)))

	box.add_child(HSeparator.new())
	box.add_child(UI.label(Lang.t("Genstande i banken"), 18, UI.GOLD))
	if Game.bank_items.is_empty():
		box.add_child(UI.label(Lang.t("Ingen."), 14, UI.DIM))
	for i in Game.bank_items.size():
		var line := _item_row(i, "bank_items")
		line.add_child(UI.button(Lang.t("Hæv"), _take_item.bind(i)))


## En række med genstandens ikon (typeikonet, indtil den er identificeret til niveau 2), navn
## og en Info-knap. Knappen til at indsætte eller hæve lægges bagefter i rækken.
func _item_row(i: int, where: String) -> HBoxContainer:
	var c := Game.active_char()
	var id := String(c[where][i])
	var lv := Game.id_level_at(c, i, where)
	var line := UI.hbox(8)
	box.add_child(line)
	if Display.item_icons():
		var ic := TextureRect.new()
		ic.texture = MordorPics.item_icon(id, lv < 2)
		ic.custom_minimum_size = Vector2(32, 32)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line.add_child(ic)
	var lbl := UI.label(Game.item_label_at(c, i, where), 15)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(UI.expand(lbl))
	line.add_child(UI.button("Info", _item_info.bind(i, where)))
	return line


## Info om en genstand i tasken eller banken: vises under Misc i karaktervinduet, som i
## butikken og under Items.
func _item_info(i: int, where: String) -> void:
	var c := Game.active_char()
	if i >= c[where].size():
		return
	var lv := Game.id_level_at(c, i, where)
	_quiet = true
	sheets.show_item(String(c[where][i]), lv >= 3, lv)
	_quiet = false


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

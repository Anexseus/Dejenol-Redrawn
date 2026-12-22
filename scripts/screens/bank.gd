extends BaseScreen
## The bank: put gold and items in safety, so they are not lost in the dungeon.

var box: VBoxContainer
var amount: LineEdit
var sheets: Sheets
var _quiet := false


func _ready() -> void:
	build("Bank", Lang.t("Guld og ting i banken er sikre, også hvis gruppen falder i dybet."), "bank")
	# As in the store: the character window on the left (Info is shown under Misc). The bag (Objects &
	# Spells) is not included, because you deposit directly from the bank list.
	sheets = Sheets.new()
	sheets.say_fn = say
	add_child(sheets)
	sheets.build()
	UI.place(sheets.char_win, 0.0, 0.0, 0.30, 0.75)
	add_child(sheets.char_win)
	add_child(sheets.obj_win)
	sheets.obj_win.visible = false
	# If something changes in the character window (for example the bag), the bank is rebuilt; but not when you just
	# show Info, so the list does not jump to the top.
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
	box.add_child(UI.label(Lang.t("Du bærer %s guld. I banken står %s guld og %d ting.") % [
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

	# Party Options as in the original (FRMCITYB.BAS:38-59); only when there are more of you in the party.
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
	box.add_child(UI.label(Lang.t("Indsæt ting fra tasken"), 18, UI.GOLD))
	if Game.bag.is_empty():
		box.add_child(UI.label(Lang.t("Tasken er tom."), 14, UI.DIM))
	for i in Game.bag.size():
		var line := _item_row(i, "bag")
		line.add_child(UI.button(Lang.t("Indsæt"), _store_item.bind(i)))

	box.add_child(HSeparator.new())
	box.add_child(UI.label(Lang.t("Ting i banken"), 18, UI.GOLD))
	if Game.bank_items.is_empty():
		box.add_child(UI.label(Lang.t("Ingen."), 14, UI.DIM))
	for i in Game.bank_items.size():
		var line := _item_row(i, "bank_items")
		line.add_child(UI.button(Lang.t("Hæv"), _take_item.bind(i)))


## A row with the item's icon (the type icon until it is identified to level 2), name
## and an Info button. The button to deposit or withdraw is added to the row afterwards.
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


## Info about an item in the bag or the bank: shown under Misc in the character window, as in
## the store and under Items.
func _item_info(i: int, where: String) -> void:
	var c := Game.active_char()
	if i >= c[where].size():
		return
	var lv := Game.id_level_at(c, i, where)
	_quiet = true
	sheets.show_item(String(c[where][i]), lv >= 3, lv)
	_quiet = false


## The amount in the field. The game itself writes 10.000, so dots, commas and spaces between the
## digits are allowed; anything else is not a number (-1).
func _value() -> int:
	var t := amount.text.strip_edges().replace(".", "").replace(",", "").replace(" ", "")
	if t == "" or not t.is_valid_int() or int(t) <= 0:
		return -1
	return int(t)


## A field that is empty or holds something other than a number: ask for an amount instead.
func _no_amount() -> bool:
	if _value() > 0:
		return false
	say(Lang.t("Skriv et beløb først."), false)
	return true


## Pool & Deposit: the whole party's gold on hand into your account.
func _pool_deposit() -> void:
	var me := Game.active_char()
	for m in Game.party:
		me["bank_gold"] = int(me["bank_gold"]) + int(m["gold"])
		m["gold"] = 0
	_done(Lang.t("Gruppens guld er sat ind på %ss konto.") % me["name"])


## Party Deposit: each deposits their own gold into their own account.
func _party_deposit() -> void:
	for m in Game.party:
		m["bank_gold"] = int(m["bank_gold"]) + int(m["gold"])
		m["gold"] = 0
	_done(Lang.t("Alle har sat deres guld i banken."))


## Party Pool & Deposit: all the others' gold, both on hand and in the bank, and your own on
## hand, into your account.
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
	if _no_amount():
		return
	var v := mini(_value(), Game.gold)
	Game.gold -= v
	Game.bank_gold += v
	_done(Lang.t("Du indsætter %s guld.") % Game.fmt(v))


func _withdraw() -> void:
	if _no_amount():
		return
	var v := mini(_value(), Game.bank_gold)
	Game.bank_gold -= v
	Game.gold += v
	_done(Lang.t("Du hæver %s guld.") % Game.fmt(v))


func _store_item(i: int) -> void:
	if i < Game.bag.size():
		Game.move_item(Game.active_char(), "bag", i, Game.active_char(), "bank_items")
		_done(Lang.t("Tingen er lagt i banken."))


func _take_item(i: int) -> void:
	if i < Game.bank_items.size():
		if Game.pack_full(Game.active_char()):
			say("%s has no free slots!" % Game.active_char()["name"], false)
			return
		Game.move_item(Game.active_char(), "bank_items", i, Game.active_char(), "bag")
		_done(Lang.t("Du tager tingen med."))


func _done(text: String) -> void:
	say(text)
	_refresh()
	Game.save_game()


# --- Controller (PadBuilding) -----------------------------------------------------------

const PAD_STEPS := [100, 500, 1000, 5000, 10000, 50000, 100000, 500000, 1000000, 5000000, 10000000]
var _pad_amt := 2


func pad_tabs() -> Array:
	var t := [["gold", "Gold"], ["bag", "Deposit items"], ["bank", "Bank items"]]
	if Game.party.size() > 1:
		t.append(["party", "Party"])
	return t


func pad_rows(tab: String) -> Array:
	var c := Game.active_char()
	var out := []
	match tab:
		"gold":
			out.append({"text": tr("Amount"), "sub": Game.fmt(PAD_STEPS[_pad_amt]), "key": "amt",
				"adjust": func(d: int): _pad_amt = clampi(_pad_amt + d, 0, PAD_STEPS.size() - 1)})
			out.append({"text": Lang.t("Indsæt alt"), "sub": Game.fmt(Game.gold), "key": "dall"})
			out.append({"text": Lang.t("Hæv alt"), "sub": Game.fmt(Game.bank_gold), "key": "wall"})
		"bag", "bank":
			var where := "bag" if tab == "bag" else "bank_items"
			for i in (c[where] as Array).size():
				var lv := Game.id_level_at(c, i, where)
				out.append({"text": Game.item_label_at(c, i, where), "i": i, "key": "%s%d" % [where, i],
					"icon": MordorPics.item_icon(String(c[where][i]), lv < 2)})
		"party":
			out.append({"text": "Pool & Deposit", "cb": _pool_deposit})
			out.append({"text": "Party Deposit", "cb": _party_deposit})
			out.append({"text": "Party Pool & Deposit", "cb": _party_pool_deposit})
	return out


func pad_detail(tab: String, r: Dictionary) -> Variant:
	var c := Game.active_char()
	match tab:
		"gold":
			return Lang.t("Du bærer %s guld. I banken står %s guld og %d ting.") % [
				Game.fmt(Game.gold), Game.fmt(Game.bank_gold), Game.bank_items.size()]
		"bag", "bank":
			if r.is_empty():
				return Lang.t("Tasken er tom.") if tab == "bag" else Lang.t("Ingen.")
			var where := "bag" if tab == "bag" else "bank_items"
			var i := int(r["i"])
			var lv := Game.id_level_at(c, i, where)
			return PadBuilding.item_card(String(c[where][i]), lv >= 3, lv)
		"party":
			return {"Pool & Deposit": Lang.t("Hele gruppens guld på hånden ind på din konto."),
				"Party Deposit": Lang.t("Hver sætter sit eget guld ind på sin egen konto."),
				"Party Pool & Deposit": Lang.t("Alle de andres guld, både på hånden og i banken, og dit eget på hånden, ind på din konto.")
				}.get(String(r.get("text", "")), "")
	return ""


func pad_actions(tab: String, r: Dictionary) -> Array:
	if r.is_empty():
		return []
	match tab:
		"gold":
			match String(r["key"]):
				"amt":
					var v := int(PAD_STEPS[_pad_amt])
					return [["A", "Deposit", func(): _pad_gold(v, true)], ["X", "Withdraw", func(): _pad_gold(v, false)]]
				"dall":
					return [["A", "Deposit", func(): _pad_gold(Game.gold, true)]]
				"wall":
					return [["A", "Withdraw", func(): _pad_gold(Game.bank_gold, false)]]
		"bag":
			return [["A", "Deposit", _store_item.bind(int(r["i"]))]]
		"bank":
			return [["A", "Withdraw", _take_item.bind(int(r["i"]))]]
		"party":
			return [["A", "Choose", r["cb"]]]
	return []


func _pad_gold(v: int, deposit: bool) -> void:
	amount.text = str(v)
	if deposit:
		_deposit()
	else:
		_withdraw()


func pad_message() -> String:
	return msg_label.text

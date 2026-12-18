extends BaseScreen
## Tag våben og rustning på gruppens medlemmer.

var selected := 0
var member_row: HBoxContainer
var detail: VBoxContainer


func _ready() -> void:
	build(Lang.t("Udstyr"), Lang.t("Vælg en eventyrer og giv dem udstyr fra tasken. Forbandede ting kan ikke tages af, før de er afforbandet i General Store."))
	member_row = UI.hbox(8)
	content.add_child(member_row)
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(p)
	detail = UI.vbox(8)
	p.add_child(detail)
	_refresh()


func _refresh() -> void:
	update_gold()
	UI.clear(member_row)
	UI.clear(detail)
	if Game.party.is_empty():
		detail.add_child(UI.label(Lang.t("Du har ingen gruppe endnu."), 18, UI.DIM))
		return
	# Hver karakter har sin egen taske: den valgte bliver den aktive.
	selected = clampi(Game.active, 0, Game.party.size() - 1)
	for i in Game.party.size():
		var b := UI.button(Game.party[i]["name"], _select.bind(i))
		if i == selected:
			b.add_theme_color_override("font_color", UI.GOLD)
			b.text = "> %s <" % Game.party[i]["name"]
		member_row.add_child(b)

	var c: Dictionary = Game.party[selected]
	detail.add_child(UI.label("%s – %s" % [c["name"], Game.char_title(c)], 24, UI.GOLD))
	detail.add_child(UI.label("Att/Def %d/%d   [%.1f]" % [Game.char_atk(c), Game.char_def(c),
		Game.weapon_dammod(c)], 16, UI.DIM))

	for slot in DB.SLOTS:
		var line := UI.hbox(8)
		detail.add_child(line)
		var label_txt := "%s: " % Lang.t(DB.SLOT_NAMES[slot])
		var cur: String = c.get(slot, "")
		label_txt += Game.item_label(cur) if cur != "" else Lang.t("(intet)")
		var cursed: bool = c.get("cursed", {}).get(slot, false)
		if cursed:
			label_txt += Lang.t("  [FORBANDET]")
		line.add_child(UI.expand(UI.label(label_txt, 16, UI.BAD if cursed else UI.TEXT)))
		if cur != "" and not cursed:
			line.add_child(UI.button(Lang.t("Tag af"), _unequip.bind(slot)))

	detail.add_child(HSeparator.new())
	detail.add_child(UI.label(Lang.t("Tasken"), 22, UI.GOLD))
	var seen := {}
	for id in Game.bag:
		if seen.has(id):
			continue
		seen[id] = true
		var it: Dictionary = DB.ITEMS[id]
		var line := UI.hbox(8)
		detail.add_child(line)
		line.add_child(UI.expand(UI.label("%s  x%d" % [Game.item_label(id), Game.bag_count(id)], 16)))
		if Game.item_slot(id) != "":
			if Game.can_use(c, id):
				line.add_child(UI.button(Lang.t("Udrust"), _equip.bind(id)))
			else:
				line.add_child(UI.label(Lang.t("kun ") + Game.guild_names(id), 14, UI.DIM))
		elif it["type"] == "stat":
			line.add_child(UI.button(Lang.t("Drik"), _use_stat.bind(id)))
	if seen.is_empty():
		detail.add_child(UI.label(Lang.t("Tasken er tom. Køb udstyr i Butikken."), 16, UI.DIM))


func _select(i: int) -> void:
	selected = i
	Game.active = i
	msg_label.text = ""
	_refresh()


func _equip(id: String) -> void:
	var c: Dictionary = Game.party[selected]
	var slot := Game.item_slot(id)
	var i := Game.bag.find(id)
	if i < 0:
		return
	Game.bag.remove_at(i)
	if c.get("cursed", {}).get(slot, false):
		Game.bag.append(id)
		say(Lang.t("%s kan ikke tage det forbandede udstyr af.") % c["name"], false)
		_refresh()
		return
	if c.get(slot, "") != "":
		Game.bag.append(c[slot])
	c[slot] = id
	Game.known_items[id] = true
	if Game.is_cursed(id):
		var cu: Dictionary = c.get("cursed", {})
		cu[slot] = true
		c["cursed"] = cu
		say(Lang.t("Av! %s er forbandet og sidder fast.") % DB.ITEMS[id]["name"], false)
		Sound.play("YEECH")
		c["mp"] = mini(int(c["mp"]), Game.max_mp_total(c))
		_refresh()
		Game.save_game()
		return
	c["mp"] = mini(int(c["mp"]), Game.max_mp_total(c))
	say(Lang.t("%s tager %s på.") % [c["name"], DB.ITEMS[id]["name"]])
	_refresh()
	Game.save_game()


func _unequip(slot: String) -> void:
	var c: Dictionary = Game.party[selected]
	if c[slot] == "" or c.get("cursed", {}).get(slot, false):
		return
	Game.bag.append(c[slot])
	c[slot] = ""
	c["mp"] = mini(int(c["mp"]), Game.max_mp_total(c))
	_refresh()
	Game.save_game()


func _use_stat(id: String) -> void:
	var c: Dictionary = Game.party[selected]
	say(Game.use_stat_item(c, id))
	_refresh()
	Game.save_game()

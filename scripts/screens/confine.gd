extends BaseScreen
## Confinement: køb, sælg og omjustér bundne væsner. Priser og lager som i originalen
## (FRMCITYC.BAS via OpenDejenol): hver slags og alignment har sin egen hylde.

var box: VBoxContainer


func _ready() -> void:
	build("Confinement", Lang.t("Her sælges bundne monstre. En ledsager kæmper på jeres side, til den falder. Højst %d ad gangen.") % Game.MAX_COMPANIONS, "confine")
	var p := UI.panel()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(p)
	# Skærmens egen rullebjælke ruller det hele (en ekstra her gav to bjælker ved siden af hinanden).
	box = UI.vbox(4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(box)
	Game.ensure_pens()
	_refresh()


## Væsner med mindst ét på en af de tre hylder, i tabellens rækkefølge.
func _stock() -> Array:
	var out := []
	if not DB.mordor_loaded:
		return _old_stock()
	for m in Game.monster_table():
		for a in Game.ALIGN_LETTER:
			if Game.pen_count(m, a) > 0:
				out.append(m)
				break
	return out


func _old_stock() -> Array:
	var out := []
	for d in range(1, mini(DB.MAX_DEPTH, 3) + 1):
		if DB.MONSTERS.has(d):
			for m in DB.MONSTERS[d]:
				if out.size() < 12 and not out.has(m):
					out.append(m)
	return out


func _src(c: Dictionary) -> Dictionary:
	if int(c.get("ref", -1)) >= 0:
		var m := Game.monster_by_ref(int(c["ref"]))
		if not m.is_empty():
			return m
	var mid := int(c.get("mid", -1))
	return DB.MONSTER_BY_ID.get(mid, {}) if DB.MONSTER_BY_ID.has(mid) else {}


func _align_of(c: Dictionary) -> String:
	return Game.ALIGN_LETTER[clampi(int(c.get("align", 1)), 0, 2)]


func _refresh() -> void:
	update_gold()
	UI.clear(box)
	box.add_child(UI.label(Lang.t("Jeres ledsagere (%d/%d)") % [Game.companions.size(), Game.MAX_COMPANIONS], 18, UI.GOLD))
	if Game.companions.is_empty():
		box.add_child(UI.label(Lang.t("Ingen."), 14, UI.DIM))
	for i in Game.companions.size():
		var c: Dictionary = Game.companions[i]
		var line := UI.hbox(6)
		box.add_child(line)
		_pic(line, c)
		# Teksten øverst og knapperne under, så de brydes til flere linjer i stedet for at
		# blive skåret af i højre side.
		var col := UI.vbox(2)
		line.add_child(UI.expand(col))
		var a := _align_of(c)
		var dead := int(c["hp"]) <= 0
		var info := Lang.t("%s (%s)  LP %d/%d") % [Game.comp_name(c), a, c["hp"], c["max_hp"]]
		info += "  –  " + ("Dead" if dead else Game.bind_describe(c))
		if int(c.get("idl", 0)) > 0:
			info += "  (" + Game.ID_LEVEL_NAMES[3 - int(c["idl"])] + ")"
		col.add_child(UI.label(info, 15, UI.BAD if dead else UI.TEXT))
		var btns := HFlowContainer.new()
		btns.add_theme_constant_override("h_separation", 6)
		btns.add_theme_constant_override("v_separation", 4)
		col.add_child(btns)
		var src := _src(c)
		if not src.is_empty():
			var sb := UI.button(Lang.t("Sælg (%s)") % Game.fmt(Game.pen_sell_price(src, a, int(c.get("idl", 0)))), _sell.bind(i))
			# En død ledsager kan ikke sælges (originalen: "We don't have any interest in dead companions!").
			sb.disabled = dead
			if dead:
				sb.tooltip_text = "We don't have any interest in dead companions!"
			btns.add_child(sb)
			if int(c.get("idl", 0)) > 0:
				var ib := UI.button("ID (%s)" % Game.fmt(_id_price(c, src)), _identify.bind(i))
				ib.disabled = dead
				btns.add_child(ib)
			var bl := int(c.get("binding", 0))
			if bl >= 0 and bl < Game.BIND_MAX:
				var bb := UI.button("Bind (%s)" % Game.fmt(Game.bind_cost(c)), _bind.bind(i))
				bb.disabled = dead
				btns.add_child(bb)
			for to in Game.ALIGN_LETTER:
				if to != a:
					var rb := UI.button("%s (%s)" % [to.to_upper(), Game.fmt(Game.pen_realign_price(src, a, to))],
						_realign.bind(i, to))
					rb.disabled = dead
					btns.add_child(rb)
		btns.add_child(UI.button(Lang.t("Slip fri"), _release.bind(i)))

	box.add_child(HSeparator.new())
	box.add_child(UI.label(Lang.t("Til salg"), 18, UI.GOLD))
	var full := Game.companions.size() >= Game.MAX_COMPANIONS
	for m in _stock():
		var line := UI.hbox(6)
		box.add_child(line)
		_pic(line, m)
		line.add_child(UI.expand(UI.label("%s  (Lvl %d)" % [m["name"], int(m.get("glvl", 1))], 15)))
		if not DB.mordor_loaded:
			var pr := int(m.get("price", 1000))
			var b0 := UI.button(Lang.t("Køb (%s)") % Game.fmt(pr), _buy.bind(m, "n", pr))
			b0.disabled = full or Game.purse < pr
			line.add_child(b0)
			continue
		for a in Game.ALIGN_LETTER:
			var n := Game.pen_count(m, a)
			var price := Game.pen_buy_price(m, a)
			var b := UI.button("%s %d  %s" % [a.to_upper(), n, Game.fmt(price) if n > 0 else "-"], _buy.bind(m, a, price))
			b.custom_minimum_size.x = 150
			b.disabled = n <= 0 or full or Game.purse < price
			line.add_child(b)


func _pic(line: HBoxContainer, m: Dictionary) -> void:
	var tex := MordorPics.monster_texture(m)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(40, 40)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line.add_child(tr)


func _heal_price(c: Dictionary) -> int:
	return (int(c["max_hp"]) - int(c["hp"])) * 20


func _buy(m: Dictionary, a: String, price: int) -> void:
	if Game.purse < price or Game.companions.size() >= Game.MAX_COMPANIONS:
		say(Lang.t("Du har ikke råd."), false)
		return
	if DB.mordor_loaded:
		if Game.pen_count(m, a) <= 0:
			return
		Game.pen_take(m, a)
	Game.pay(Game.active_char(), price)
	var c := Game.make_companion(Game.make_monster(m), mini(10, 5 + int(m.get("found", 1))), 0)
	c["align"] = Game.ALIGN_LETTER.find(a)
	Game.companions.append(c)
	Sound.monster_cry(m)
	say(Lang.t("%s er nu bundet til gruppen.") % m["name"])
	_refresh()
	Game.save_game()


## Salg: væsnet kommer på hylden igen (medmindre det er fra byens niveau).
func _sell(i: int) -> void:
	var c: Dictionary = Game.companions[i]
	var src := _src(c)
	if src.is_empty():
		return
	if int(c["hp"]) <= 0:
		say("We don't have any interest in dead companions!", false)
		return
	var a := _align_of(c)
	var price := Game.pen_sell_price(src, a, int(c.get("idl", 0)))
	Game.pen_put(src, a)
	Game.gold += price
	Game.companions.remove_at(i)
	say(Lang.t("%s er solgt for %s guld.") % [c["name"], Game.fmt(price)])
	_refresh()
	Game.save_game()


func _realign(i: int, to: String) -> void:
	var c: Dictionary = Game.companions[i]
	var src := _src(c)
	if src.is_empty():
		return
	var price := Game.pen_realign_price(src, _align_of(c), to)
	if Game.purse < price:
		say(Lang.t("Du har ikke råd."), false)
		return
	Game.pay(Game.active_char(), price)
	c["align"] = Game.ALIGN_LETTER.find(to)
	Sound.play("MAGIC2")
	_refresh()
	Game.save_game()


func _heal(i: int) -> void:
	var c: Dictionary = Game.companions[i]
	var price := _heal_price(c)
	if Game.purse < price:
		say(Lang.t("Du har ikke råd."), false)
		return
	Game.pay(Game.active_char(), price)
	c["hp"] = c["max_hp"]
	say(Lang.t("%s er helbredt.") % c["name"])
	_refresh()
	Game.save_game()


func _release(i: int) -> void:
	var c: Dictionary = Game.companions[i]
	Game.companions.remove_at(i)
	say(Lang.t("%s forsvinder ud i natten.") % c["name"], false)
	_refresh()
	Game.save_game()


## fn33E9: 0,13 × værdien / ((lager/2 + 1) × 0,9) / ID-trin + 1.
func _id_price(c: Dictionary, src: Dictionary) -> int:
	var idl := int(c.get("idl", 0))
	if idl <= 0:
		return 0
	var n := mini(Game.pen_count(src, _align_of(c)), 9)
	return Game.round_even(0.13 * Game.creature_value(src) / ((n / 2.0 + 1.0) * 0.9) / idl + 1.0)


func _identify(i: int) -> void:
	var c: Dictionary = Game.companions[i]
	var src := _src(c)
	var price := _id_price(c, src)
	if Game.purse < price:
		say(Lang.t("Du har ikke råd."), false)
		return
	Game.pay(Game.active_char(), price)
	c["idl"] = int(c["idl"]) - 1
	Game.lib_file_companion(Game.active_char(), c)
	_refresh()
	Game.save_game()


## Bind: op til 4 binding-niveauer ad gangen, højst 12 (FRMCITYC.BAS).
func _bind(i: int) -> void:
	var c: Dictionary = Game.companions[i]
	if int(c.get("binding", 0)) < 0:
		say("You cannot bind a companion that has joined you free of will.", false)
		return
	var price := Game.bind_cost(c)
	if Game.purse < price:
		say("Not enough gold!", false)
		return
	Game.pay(Game.active_char(), price)
	c["binding"] = mini(int(c.get("binding", 0)) + Game.BIND_STEP, Game.BIND_MAX)
	say("%s is now bound at level %d." % [Game.comp_name(c), int(c["binding"])])
	_refresh()
	Game.save_game()

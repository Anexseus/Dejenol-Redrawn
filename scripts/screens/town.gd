extends Control
## Byen som i originalen: værktøjslinje øverst, karaktervinduet med faneblade,
## The City, Objects & Spells, Party Information og Messages.

var start_msg := ""
var sheets: Sheets
var from_dungeon := false
var reopen := ""   # F8: bygningen, der var åben, åbnes igen efter skiftet
var party_box: VBoxContainer
var party_extra: HBoxContainer
var tool_label: Label
var city_grid: GridContainer
var log_label: RichTextLabel


func setup(args: Dictionary) -> void:
	start_msg = String(args.get("msg", ""))
	from_dungeon = bool(args.get("from_dungeon", false))
	reopen = String(args.get("reopen", ""))


func _ready() -> void:
	Game.depth = 0
	# I byen kommer livspoint og magi tilbage, og gift og sygdom bliver kureret.
	Game.cure_ailments()
	for c in Game.alive_members():
		# Kun ved ankomst fra dybet; hvilen heler og ælder efter hvor såret man var.
		var before := Game.age_in_days(c)
		var r := Game.rest_in_town(c) if from_dungeon else ""
		# Gruppens første person "vender butikken" med de dage, hvilen tog.
		if from_dungeon and c == Game.party[0]:
			Game.replenish_store(Game.age_in_days(c) - before)
			# Livligere butik (valg): fire ekstra omgange med den højeste chance (50 %), uanset hvile.
			# Kun butikken; Confinement følger stadig originalen.
			if Display.busy_store:
				for i in 4:
					Game.replenish_store(50, false)
		c["hp"] = c["max_hp"]
		c["mp"] = Game.max_mp_total(c)
		if r != "":
			start_msg += ("\n" if start_msg != "" else "") + r
	# Døde i gruppen bringes til morguen og forlader gruppen.
	for nm in Game.drop_dead():
		start_msg += ("\n" if start_msg != "" else "") + Lang.t("%s ligger nu i morguen.") % nm
	for c in Game.party:
		var carry := String(c.get("carrying", ""))
		if carry != "" and from_dungeon:
			c["carrying"] = ""
			start_msg += ("\n" if start_msg != "" else "") + Lang.t("%s er bragt til morguen.") % carry
	Game.save_game()

	add_child(UI.desktop())

	# --- Værktøjslinje ---
	var bar := UI.yellow_panel()
	if UI.skinned:
		# Fantasy-brugerflade: mørk bjælke i stil med vinduernes titelbjælker.
		bar = PanelContainer.new()
		bar.add_theme_stylebox_override("panel", UI.skin_box("titlebar", [12, 4, 12, 4], [8, 3, 20, 3]))
	bar.anchor_right = 1.0
	bar.offset_bottom = 36
	add_child(bar)
	var bh := UI.hbox(4)
	bar.add_child(bh)
	for t in [["Help", _help], ["Manual", func(): ManualDialog.open(self)], ["Exp", _exp_info], ["Join", _ask_join], ["Save", _save],
			["Game Options", open_options]]:
		var tb := UI.button(t[0], t[1])
		tb.add_theme_font_size_override("font_size", 12)
		bh.add_child(tb)
	tool_label = UI.label("", 12, UI.SKIN_TITLE if UI.skinned else UI.TEXT)
	tool_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tool_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(tool_label)

	var desk := Control.new()
	desk.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk.offset_top = 38
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desk)

	# --- Karaktervinduet og Objects & Spells (fælles med dybet) ---
	sheets = Sheets.new()
	sheets.say_fn = say
	sheets.changed_fn = _refresh_rest
	add_child(sheets)
	sheets.build()
	UI.place(sheets.char_win, 0.0, 0.0, 0.30, 0.72)
	WinLayout.manage(sheets.char_win, "town", "char")
	desk.add_child(sheets.char_win)

	# --- The City ---
	var city := UI.window("The City")
	UI.place(city, 0.30, 0.0, 0.80, 0.40)
	WinLayout.manage(city, "town", "city")
	desk.add_child(city)
	var cc := CenterContainer.new()
	UI.window_body(city).add_child(cc)
	var grid := GridContainer.new()
	city_grid = grid
	var with_tavern := Tavern.enabled()
	grid.columns = 5 if with_tavern else 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 6)
	cc.add_child(grid)
	# Alt-tasterne fra frmCityMain (FRMCTYM.BAS:35-58): S, M, G, D, C, R, B og X.
	_building(grid, "store", "General Store", "shop", "s")
	_building(grid, "morgue", "Morgue", "temple", "m")
	_building(grid, "guilds", "Guilds", "guild", "g")
	_building(grid, "dungeon", "Dungeon", "", "d")
	_building(grid, "confine", "Confinement", "confine", "c")
	_building(grid, "seer", "Seer", "seer", "r")
	_building(grid, "bank", "Bank", "bank", "b")
	# Tavernaen fra Mordor II (kan slås fra under Game Options).
	if with_tavern:
		_building(grid, "tavern", "Tavern", "tavern", "t")
	grid.add_child(UI.picture_button(MordorPics.ui_texture("exit"), "Exit", _ask_quit, _bsize(), "x"))

	UI.place(sheets.obj_win, 0.62, 0.40, 1.0, 0.80)
	WinLayout.manage(sheets.obj_win, "town", "objects")
	desk.add_child(sheets.obj_win)

	# --- Party Information ---
	var pw := UI.window("Party Information")
	UI.place(pw, 0.0, 0.72, 0.30, 1.0)
	WinLayout.manage(pw, "town", "party")
	desk.add_child(pw)
	var pbody := UI.vbox(4)
	UI.window_body(pw).add_child(pbody)
	var head := UI.hbox(4)
	pbody.add_child(head)
	for h in [["Name", 0], ["Exp", 44], ["Hits", 66], ["Spells", 50], ["Status", 62], ["Option", 56]]:
		var hl := UI.label(h[0], 14)
		if int(h[1]) == 0:
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			hl.custom_minimum_size.x = h[1]
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(hl)
	var yp := UI.yellow_panel()
	pbody.add_child(UI.expand(yp))
	party_box = UI.vbox(1)
	yp.add_child(party_box)
	party_extra = UI.hbox(4)
	pbody.add_child(party_extra)
	var pbtn := UI.hbox(6)
	pbody.add_child(pbtn)
	pbtn.add_child(UI.button("Switch To", _switch_next))
	pbtn.add_child(UI.button("Options", _party_options))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pbtn.add_child(sp)
	pbtn.add_child(UI.button("Leave", _leave))

	# --- Messages ---
	var mw := UI.window("Messages")
	UI.place(mw, 0.30, 0.80, 1.0, 1.0)
	WinLayout.manage(mw, "town", "messages")
	desk.add_child(mw)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 14)
	log_label.add_theme_font_size_override("bold_font_size", 14)
	var lbg := StyleBoxFlat.new()
	lbg.bg_color = Color.WHITE
	lbg.border_color = UI.SHADOW
	lbg.set_border_width_all(2)
	lbg.set_content_margin_all(4)
	log_label.add_theme_stylebox_override("normal", UI.skinned_or("field", lbg))
	UI.window_body(mw).add_child(log_label)
	say("[color=#000080]Welcome to Mordor![/color]")
	if start_msg != "":
		say(start_msg)
	if Game.party.is_empty():
		say(Lang.t("Ingen karakter er indlæst – gå til hovedmenuen."))
	_refresh()
	if reopen != "":
		Game.goto.call_deferred(reopen, {})


## Controlleren starter på General Store.
func pad_first() -> Control:
	if has_popup():
		return Pad.first_focusable(_popup)
	return Pad.first_focusable(city_grid) if city_grid != null else null


# --- Bygninger som popup-vinduer ---------------------------------------------------

var _popup: Control = null
var _popup_holder: Control = null


func has_popup() -> bool:
	return _popup_holder != null and is_instance_valid(_popup_holder)


## Åbn en bygning (en skærm som butikken) som flytbare vinduer oven på byen.
func open_popup(p: Control) -> void:
	if has_popup():
		_popup_holder.queue_free()
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_to_group("popup_root")
	add_child(holder)
	# Byen ses bagved, men kan ikke bruges, mens bygningen er åben.
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.22)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(shade)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Samme flade som byens vinduer (under værktøjslinjen), så vinduerne passer oven i hinanden.
	p.offset_top = 38
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(p)
	_popup_holder = holder
	_popup = p
	_popupify(p)
	_lock_town_focus(true)


func close_popup(msg: String = "") -> void:
	if has_popup():
		_popup_holder.queue_free()
	_popup_holder = null
	_popup = null
	_lock_town_focus(false)
	sheets.char_win.visible = true
	sheets.obj_win.visible = true
	_refresh()
	if msg != "":
		say(msg)


var _focus_saved := {}


## Mens en bygning er åben, kan controlleren ikke markere noget i byen bagved.
func _lock_town_focus(lock: bool) -> void:
	if lock:
		_focus_saved = {}
		_collect_focus(self)
	else:
		for n in _focus_saved:
			if is_instance_valid(n):
				(n as Control).focus_mode = _focus_saved[n]
				if (n as Control).get_meta("pad_skip_lock", false):
					n.remove_meta("pad_skip")
					n.remove_meta("pad_skip_lock")
		_focus_saved = {}


func _collect_focus(n: Node) -> void:
	if n == _popup_holder:
		return
	var c := n as Control
	if c != null and (c is BaseButton or c is ItemList or c is LineEdit or c is Slider or c.focus_mode != Control.FOCUS_NONE):
		_focus_saved[c] = c.focus_mode
		c.focus_mode = Control.FOCUS_NONE
		if not c.has_meta("pad_skip"):
			c.set_meta("pad_skip", true)
			c.set_meta("pad_skip_lock", true)
	for ch in n.get_children():
		_collect_focus(ch)


func _popupify(p: Control) -> void:
	var name_key := String(p.get_meta("popup", "bld"))
	for ch in p.get_children():
		if ch is Control and (ch as Control).has_meta("desktop"):
			ch.queue_free()
	# Bygningens egne karakter-/genstandsvinduer starter, hvor byens står.
	var ps = p.get("sheets")
	if ps != null:
		for pair in [[ps.char_win, sheets.char_win, "char"], [ps.obj_win, sheets.obj_win, "objects"]]:
			var pw: Control = pair[0]
			if pw != null and is_instance_valid(pw) and pw.is_inside_tree():
				# Hver bygning husker selv, hvor dens karakter-/genstandsvindue står.
				WinLayout.manage_like(pw, pair[1], "town", "bld_%s_%s" % [name_key, pair[2]])
				(pair[1] as Control).visible = false
	# Bygningens hovedvindue: et almindeligt BaseScreen-vindue, eller et centreret vindue.
	var bw = p.get("win")
	if bw is PanelContainer:
		UI.place(bw, 0.16, 0.08, 0.84, 0.92)
		WinLayout.manage(bw, "town", "bld_" + name_key)
		return
	for ch in p.get_children():
		if ch is CenterContainer and ch.get_child_count() > 0 and ch.get_child(0) is PanelContainer:
			_uncenter.call_deferred(p, ch, name_key)
			return


## Et centreret vindue løftes ud af sin CenterContainer, så det kan flyttes og trækkes.
func _uncenter(p: Control, cc: CenterContainer, name_key: String) -> void:
	if not is_instance_valid(p) or not is_instance_valid(cc):
		return
	await get_tree().process_frame
	if not is_instance_valid(p) or not is_instance_valid(cc):
		return
	var w: PanelContainer = cc.get_child(0)
	var r := Rect2(w.global_position - p.global_position, w.size)
	var sz := p.size
	if sz.x <= 0 or sz.y <= 0:
		return
	cc.remove_child(w)
	p.add_child(w)
	w.anchor_left = r.position.x / sz.x
	w.anchor_top = r.position.y / sz.y
	w.anchor_right = r.end.x / sz.x
	w.anchor_bottom = r.end.y / sz.y
	w.offset_left = 0
	w.offset_top = 0
	w.offset_right = 0
	w.offset_bottom = 0
	cc.queue_free()
	WinLayout.manage(w, "town", "bld_" + name_key)


func say(text: String) -> void:
	log_label.append_text(Lang.msg(text) + "\n")
	Sound.ding()


func _building(grid: GridContainer, pic: String, title: String, screen: String, key: String) -> void:
	var cb: Callable = _enter_dungeon
	if screen != "":
		cb = func(): Game.goto(screen, {})
	grid.add_child(UI.picture_button(MordorPics.ui_texture(pic), title, cb, _bsize(), key))


## Med Tavernaen er der 9 bygninger i 5 kolonner, så billederne bliver lidt mindre.
func _bsize() -> Vector2:
	return Vector2(118, 86) if Tavern.enabled() else Vector2(138, 100)


## Byens øvrige taster som i originalen (fn1521): Alt+1-4 skifter karakter, n = næste,
## a = bed om at slutte sig til, Alt+L = forlad gruppen, Alt+P = saml gruppens guld,
## q = tilbage til hovedmenuen, F1 = hjælp, F-tasterne og Ctrl+bogstav = faneblade.
func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	# En åben bygning har sine egne taster; Esc lukker den.
	if has_popup():
		if k.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			UI.press_access(get_tree(), "x")
		return
	var action := Callable()
	if sheets.handle_key(k):
		get_viewport().set_input_as_handled()
		return
	if k.alt_pressed and not k.ctrl_pressed:
		if k.keycode >= KEY_1 and k.keycode <= KEY_4:
			var n := int(k.keycode - KEY_1)
			if n < Game.party.size():
				action = _switch_to.bind(n)
		elif k.keycode == KEY_L:
			action = _leave
		elif k.keycode == KEY_P:
			action = _pool_gold
	elif not k.ctrl_pressed:
		match k.keycode:
			KEY_N:
				action = _switch_next
			KEY_A:
				action = _ask_join
			KEY_Q:
				action = _ask_quit
			KEY_F1:
				action = _help
	if action.is_valid():
		get_viewport().set_input_as_handled()
		action.call()


## Alt+P: hele gruppens guld samles hos den aktive karakter.
func _pool_gold() -> void:
	var c := _cur()
	if not c.has("name"):
		return
	var total := 0
	for o in Game.party:
		if o != c:
			total += int(o["gold"])
			o["gold"] = 0
	c["gold"] = int(c["gold"]) + total
	say(Lang.t("%s har nu gruppens guld: %s.") % [c["name"], Game.fmt(int(c["gold"]))])
	Game.save_game()
	_refresh()


## Exit og q spørger først, som originalens "Exit to Main Menu?".
func _ask_quit() -> void:
	var d := ConfirmationDialog.new()
	d.title = "EXIT"
	d.dialog_text = Lang.t("Tilbage til hovedmenuen?")
	d.ok_button_text = Lang.t("Ja")
	d.cancel_button_text = Lang.t("Nej")
	d.confirmed.connect(_quit_to_title)
	d.canceled.connect(d.queue_free)
	add_child(d)
	UI.popup_dialog(d)


# --- Opdatering -------------------------------------------------------------

func _cur() -> Dictionary:
	return Game.active_char()


func _refresh() -> void:
	Game.active = clampi(Game.active, 0, maxi(0, Game.party.size() - 1))
	sheets.refresh()
	_refresh_rest()


func _refresh_rest() -> void:
	var c := _cur()
	if not c.has("name"):
		return
	var need := Game.xp_needed(c) - int(c["xp"])
	var line2 := "You need %d more experience for level %d." % [need, int(c["level"]) + 1]
	if need <= 0:
		line2 = "You are Pinned." if Game.is_pinned(c) else "You have enough experience to make a level."
	tool_label.text = "You have a total of %s Gold.\n%s" % [Game.fmt(int(c["gold"]) + int(c["bank_gold"])), line2]
	_refresh_party()


# --- Objects & Spells ---------------------------------------------------------

# --- Party --------------------------------------------------------------------

func _refresh_party() -> void:
	UI.clear(party_box)
	for i in Game.party.size():
		var c: Dictionary = Game.party[i]
		var r := UI.hbox(4)
		party_box.add_child(r)
		var nb := Button.new()
		nb.text = String(c["name"])
		nb.flat = true
		nb.clip_text = true
		nb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nb.focus_mode = Control.FOCUS_NONE
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.add_theme_font_size_override("font_size", 14)
		var ncol := UI.GOOD if i == Game.active else UI.TEXT
		for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
			nb.add_theme_color_override(cn, ncol)
		nb.pressed.connect(_switch_to.bind(i))
		ItemDrag.make_give_target(nb, c, say, func():
			sheets.refresh()
			_refresh_rest())
		r.add_child(nb)
		var tag: Array = Game.level_tag(c)
		var tl := UI.label(String(tag[0]), 13, tag[1])
		tl.custom_minimum_size.x = 44
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.clip_text = true
		tl.tooltip_text = String(tag[2])
		tl.mouse_filter = Control.MOUSE_FILTER_PASS
		r.add_child(tl)
		var st := Game.status_text(c)
		var dmode := String(c.get("default_mode", "fight"))
		var mode := "Spell" if dmode.begins_with("spell:") else dmode.capitalize()
		var cells := [["%d/%d" % [c["hp"], c["max_hp"]], 66, UI.hp_color(c)], [str(c["mp"]), 50, UI.MANA],
			[st, 62, UI.MANA if st == "OK" else UI.BAD], [mode, 56, UI.GOLD]]
		for cell in cells:
			var l := UI.label(cell[0], 14, cell[2])
			l.custom_minimum_size.x = cell[1]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			r.add_child(l)


## Game Options i byen: sprogskift tegner byen igen; Modern UI toner over.
func open_options() -> void:
	var d := OptionsDialog.open(self, true, func(): Game.goto("town", {}))
	d.on_ui = func(on: bool):
		if on != Display.modern:
			toggle_modern()


## F8 (main.gd): skift mellem Modern UI og originalens udseende; byen tegnes om.
## Er en bygning åben (fx butikken), tegnes den også om og åbnes igen.
func toggle_modern() -> void:
	var bld := ""
	if has_popup() and _popup != null and _popup.has_meta("popup"):
		bld = String(_popup.get_meta("popup"))
	UI.crossfade(get_tree())
	Display.set_modern(not Display.modern)
	Game.goto.call_deferred("town", {"redraw": true, "reopen": bld})


func _switch_to(i: int) -> void:
	Game.active = i
	_refresh()


func _switch_next() -> void:
	if Game.party.size() > 1:
		Game.active = (Game.active + 1) % Game.party.size()
	_refresh()


## Party Options: hvad karakteren gør som standard, når en kamp begynder.
func _party_options() -> void:
	UI.clear(party_extra)
	var c := _cur()
	if not c.has("name"):
		return
	party_extra.add_child(UI.label("Default:", 13))
	var modes := ["none", "fight", "defend"]
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	for m in ["Nothing", "Fight", "Defend"]:
		opt.add_item(m)
	# Combat Setting kan også være en besværgelse, som så kastes hver runde.
	for sid in Game.spells_for(c):
		var t := String(DB.SPELLS[sid].get("type", ""))
		if t in ["dmg_one", "dmg_all", "banish", "charm", "heal_one", "heal_all", "protect", "cure_par"]:
			modes.append("spell:" + String(sid))
			opt.add_item("Spell - %s" % DB.SPELLS[sid]["name"])
	opt.select(maxi(0, modes.find(String(c.get("default_mode", "fight")))))
	opt.item_selected.connect(func(i: int):
		c["default_mode"] = modes[i]
		Game.save_game()
		_refresh_party())
	party_extra.add_child(opt)
	party_extra.add_child(UI.button("OK", func(): UI.clear(party_extra)))


## Andre karakterer i byen kan slutte sig til (med deres kode), som i originalen.
func _ask_join() -> void:
	UI.clear(party_extra)
	var names := Game.joinable()
	if names.is_empty():
		say(Lang.t("Der er ingen andre karakterer i byen, som kan slutte sig til."))
		return
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	for nm in names:
		opt.add_item(String(nm))
	party_extra.add_child(UI.expand(opt))
	var pw := LineEdit.new()
	pw.secret = true
	pw.placeholder_text = Lang.t("Kode")
	pw.custom_minimum_size.x = 80
	party_extra.add_child(pw)
	party_extra.add_child(UI.button("Join", func():
		say(Game.join(String(names[opt.selected]), pw.text))
		UI.clear(party_extra)
		_refresh()))


func _leave() -> void:
	if Game.party.size() <= 1:
		say(Lang.t("Brug Exit for at forlade spillet med den sidste karakter."))
		return
	var nm := String(_cur()["name"])
	Game.leave(Game.active)
	say(Lang.t("%s forlader gruppen.") % nm)
	_refresh()


# --- Værktøjslinje ---------------------------------------------------------------

func _help() -> void:
	say(Lang.t("[color=#000080]Taster i dybet: pile = gå, F = Fight, D = Defend (i kamp), Mellemrum = stop/trapper, ")
		+ Lang.t("O = åbn kiste, 1-4/klik på monster = monstergruppe, Shift+1-0 = buffers, N = næste karakter, ")
		+ Lang.t("P/L = saml lig op/læg fra, J = lad monstre slutte sig til.[/color]"))
	say(Lang.t("[color=#000080]Taster i byen: Alt + det understregede bogstav = bygning eller knap, Alt+1-4 = vælg karakter, ")
		+ Lang.t("N = næste karakter, A = bed om at slutte sig til, Alt+L = forlad gruppen, Alt+P = saml guldet, Q = hovedmenu, ")
		+ Lang.t("F2/F3/F4/F6/F7/F9 eller Ctrl+L/S/R/C/G/B/M = faneblade, Ctrl+I/P/O = Items/Spells/Companions.[/color]"))
	say("[color=#000080]Controller: D-pad/stick = move (town: select), A = Fight / open chest / stairs (town: choose), B = Stop / back, X = Cast spell / use item, Y = Defend / pick up body, LB/RB = strafe (town: switch character), LT = next monster group, RT = next character, Back/View = large map, Start = Game Options.[/color]")


func _exp_info() -> void:
	var c := _cur()
	if not c.has("name"):
		return
	say(Lang.t("%s: %s experience. Næste niveau i %s kræver %s experience og %s guld.%s") % [c["name"],
		Game.fmt(int(c["xp"])), DB.GUILDS[c["guild"]]["name"], Game.fmt(Game.xp_needed(c)), Game.fmt(Game.level_fee(c)),
		(" Quest: " + Game.quest_text(c)) if Game.quest_text(c) != "" else ""])


func _save() -> void:
	Game.save_game()
	say(Lang.t("Gemt."))


func _enter_dungeon() -> void:
	if Game.party_dead():
		say(Lang.t("[color=#a00000]Ingen i gruppen er i live. Besøg morguen.[/color]"))
		return
	Game.depth = 1
	Game.pos = Vector2i(1, 1)
	Game.facing = 1
	Game.goto("dungeon", {"arrive": true, "from_town": true, "enter_room": true,
		"msg": Lang.t("Du stiger ned ad trapperne til første niveau.")})


func _quit_to_title() -> void:
	Game.end_session()
	Game.goto("title", {})

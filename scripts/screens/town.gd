extends Control
## The town as in the original: toolbar at the top, the character window with tabs,
## The City, Objects & Spells, Party Information and Messages.

var start_msg := ""
var sheets: Sheets
var from_dungeon := false
var reopen := ""   # F8: the building that was open is opened again after the switch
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
	# In town hit points and magic come back, and poison and disease are cured.
	Game.cure_ailments()
	for c in Game.alive_members():
		# Only on arrival from the dungeon; the rest heals and ages by how wounded you were.
		var before := Game.age_in_days(c)
		var r := Game.rest_in_town(c) if from_dungeon else ""
		# The party's first person "turns over the store" with the days the rest took.
		if from_dungeon and c == Game.party[0]:
			Game.replenish_store(Game.age_in_days(c) - before)
			# Livelier store (option): four extra rounds with the highest chance (50 %), regardless of rest.
			# Only the store; Confinement still follows the original.
			if Display.busy_store:
				for i in 4:
					Game.replenish_store(50, false)
		c["hp"] = c["max_hp"]
		c["mp"] = Game.max_mp_total(c)
		if r != "":
			start_msg += ("\n" if start_msg != "" else "") + r
	# The dead in the party are brought to the morgue and leave the party.
	for nm in Game.drop_dead():
		start_msg += ("\n" if start_msg != "" else "") + Lang.t("%s ligger nu i lighuset.") % nm
	for c in Game.party:
		var carry := String(c.get("carrying", ""))
		if carry != "" and from_dungeon:
			c["carrying"] = ""
			start_msg += ("\n" if start_msg != "" else "") + Lang.t("%s er bragt til lighuset.") % carry
	Game.save_game()
	pad_mode = UI.pad_ui
	if pad_mode:
		_build_pad_town()
	else:
		_build_desk()
	say("[color=#000080]Welcome to Mordor![/color]")
	if start_msg != "":
		say(start_msg)
	if Game.party.is_empty():
		say(Lang.t("Ingen karakter er indlæst – gå til hovedmenuen."))
	_refresh()
	if reopen != "":
		Game.goto.call_deferred(reopen, {})


## The normal layout: toolbar, the windows with character, the town, party and messages.
func _build_desk() -> void:
	add_child(UI.desktop())

	# --- Toolbar ---
	var bar := UI.yellow_panel()
	if UI.skinned:
		# Fantasy UI: dark bar in the style of the windows' title bars.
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

	# --- The character window and Objects & Spells (shared with the dungeon) ---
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
	# The Alt keys from frmCityMain (FRMCTYM.BAS:35-58): S, M, G, D, C, R, B and X.
	_building(grid, "store", "General Store", "shop", "s")
	_building(grid, "morgue", "Morgue", "temple", "m")
	_building(grid, "guilds", "Guilds", "guild", "g")
	_building(grid, "dungeon", "Dungeon", "", "d")
	_building(grid, "confine", "Confinement", "confine", "c")
	_building(grid, "seer", "Seer", "seer", "r")
	_building(grid, "bank", "Bank", "bank", "b")
	# The tavern from Mordor II (can be turned off under Game Options).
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
	for h in [["Name", 0], ["Exp", 44], ["Hits", 66], ["Mana" if Lang.lang() == "da" else "Spells", 50], ["Status", 62], ["Option", 56]]:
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


# --- Controller layout ----------------------------------------------------------
## When the controller is used (UI.pad_ui): big building pictures in the middle of the screen, the party as cards
## at the bottom and the buttons at the bottom right. The buildings open as before.

const PAD_STRIP := 0.17
var pad_mode := false
var pad_party: HBoxContainer
var pad_desc: Label
var pad_sheet := false
var pad_sheet_ui: PadSheet
var pad_prompts: VBoxContainer

const PAD_DESC := {
	"General Store": "Buy, sell and identify items.",
	"Morgue": "Raise the dead and cure the party.",
	"Guilds": "Join a guild, train levels, learn spells and take quests.",
	"Dungeon": "Go down into the dungeon.",
	"Confinement": "Buy and sell companions.",
	"Seer": "Find lost characters and items.",
	"Bank": "Store gold and items.",
	"Tavern": "Hear rumours and take bounties.",
}


func _build_pad_town() -> void:
	var bg := TextureRect.new()
	var bt := load("res://own_art/ui/bg/title_bg.png") if ResourceLoader.exists("res://own_art/ui/bg/title_bg.png") else null
	if bt != null:
		bg.texture = bt
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.modulate = Color(0.32, 0.3, 0.3)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var desk := Control.new()
	desk.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(desk)

	var title := UI.label("The City", 30, UI.SKIN_TITLE)
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 6)
	title.position = Vector2(24, 14)
	desk.add_child(title)
	var info := PadHud.chip()
	info.anchor_left = 1.0
	info.anchor_right = 1.0
	info.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	info.offset_right = -16
	info.offset_top = 14
	desk.add_child(info)
	tool_label = UI.label("", 14, PadHud.TEXT)
	tool_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	info.add_child(tool_label)

	# The buildings as big pictures.
	var cc := CenterContainer.new()
	cc.anchor_right = 1.0
	cc.anchor_bottom = 1.0 - PAD_STRIP
	cc.offset_top = 60
	cc.offset_bottom = -90
	desk.add_child(cc)
	var grid := GridContainer.new()
	city_grid = grid
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 14)
	cc.add_child(grid)
	var list := [["store", "General Store", "shop"], ["morgue", "Morgue", "temple"], ["guilds", "Guilds", "guild"],
		["dungeon", "Dungeon", ""], ["confine", "Confinement", "confine"], ["seer", "Seer", "seer"], ["bank", "Bank", "bank"]]
	if Tavern.enabled():
		list.append(["tavern", "Tavern", "tavern"])
	for e in list:
		var cb: Callable = _enter_dungeon
		if String(e[2]) != "":
			var scr := String(e[2])
			cb = func(): Game.goto(scr, {})
		var pb := UI.picture_button(MordorPics.ui_texture(String(e[0])), String(e[1]), cb, Vector2(230, 166))
		grid.add_child(pb)
		var btn := pb.get_child(0) as Control
		var lbl := pb.get_child(pb.get_child_count() - 1) as Label
		if lbl != null:
			lbl.add_theme_font_size_override("font_size", 18)
			lbl.add_theme_color_override("font_color", PadHud.TEXT)
			lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			lbl.add_theme_constant_override("outline_size", 5)
		var nm := String(e[1])
		btn.focus_mode = Control.FOCUS_ALL
		# The selected building glows (golden halo behind the picture and a gold edge), the others are dimmed.
		var glow := Panel.new()
		var gs := StyleBoxFlat.new()
		gs.bg_color = Color(1.0, 0.78, 0.3, 0.55)
		gs.shadow_color = Color(1.0, 0.72, 0.22, 0.75)
		gs.shadow_size = 9
		gs.set_corner_radius_all(6)
		gs.set_expand_margin_all(2)
		glow.add_theme_stylebox_override("panel", gs)
		glow.show_behind_parent = true
		var edge := Panel.new()
		var es := StyleBoxFlat.new()
		es.draw_center = false
		es.border_color = Color(1.0, 0.86, 0.45)
		es.set_border_width_all(3)
		es.set_corner_radius_all(4)
		es.set_expand_margin_all(2)
		edge.add_theme_stylebox_override("panel", es)
		for gp in [glow, edge]:
			gp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			gp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gp.visible = false
			btn.add_child(gp)
		pb.modulate = Color(0.68, 0.68, 0.68)
		btn.focus_entered.connect(func():
			if pad_desc != null:
				pad_desc.text = Lang.msg(nm) + "\n" + Lang.msg(String(PAD_DESC.get(nm, "")))
			glow.visible = true
			edge.visible = true
			pb.modulate = Color.WHITE
			if lbl != null:
				lbl.add_theme_color_override("font_color", Color(1.0, 0.83, 0.42)))
		btn.focus_exited.connect(func():
			glow.visible = false
			edge.visible = false
			pb.modulate = Color(0.68, 0.68, 0.68)
			if lbl != null:
				lbl.add_theme_color_override("font_color", PadHud.TEXT))

	# The selected building (left) and the buttons (right) above the party strip.
	pad_desc = UI.label("", 17, PadHud.TEXT)
	pad_desc.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	pad_desc.add_theme_constant_override("outline_size", 5)
	pad_desc.anchor_top = 1.0 - PAD_STRIP
	pad_desc.anchor_bottom = 1.0 - PAD_STRIP
	pad_desc.offset_left = 24
	pad_desc.offset_top = -112
	pad_desc.offset_bottom = -54
	pad_desc.offset_right = 700
	pad_desc.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	desk.add_child(pad_desc)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.anchor_top = 1.0 - PAD_STRIP
	log_label.anchor_bottom = 1.0 - PAD_STRIP
	log_label.offset_left = 24
	log_label.offset_right = 700
	log_label.offset_bottom = -6
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_label.add_theme_font_size_override("normal_font_size", 14)
	log_label.add_theme_color_override("default_color", PadHud.DIM)
	log_label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	log_label.get_v_scroll_bar().self_modulate = Color(1, 1, 1, 0)   # no yellow scroll bar in the middle of the picture
	desk.add_child(log_label)
	# Exactly two lines, so half a cut-off line does not poke up above the description.
	var lh := log_label.get_theme_font("normal_font").get_height(14)
	log_label.offset_top = -6 - ceilf(lh * 2.0) - 1
	pad_prompts = UI.vbox(6)
	pad_prompts.anchor_left = 1.0
	pad_prompts.anchor_right = 1.0
	pad_prompts.anchor_top = 1.0 - PAD_STRIP
	pad_prompts.anchor_bottom = 1.0 - PAD_STRIP
	pad_prompts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pad_prompts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pad_prompts.offset_right = -16
	pad_prompts.offset_bottom = -8
	pad_prompts.alignment = BoxContainer.ALIGNMENT_END
	pad_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk.add_child(pad_prompts)
	pad_party = PadHud.strip(desk, PAD_STRIP)
	party_box = UI.vbox(0)
	party_extra = UI.hbox(0)

	# Character sheet and bag (X): the same windows as in the normal layout.
	sheets = Sheets.new()
	sheets.say_fn = say
	sheets.changed_fn = _refresh_rest
	add_child(sheets)
	sheets.build()
	pad_sheet_ui = PadSheet.new()
	pad_sheet_ui.setup(sheets)
	desk.add_child(pad_sheet_ui)
	pad_sheet_ui.anchor_bottom = 1.0 - PAD_STRIP
	_pad_prompts()


func _pad_prompts() -> void:
	if pad_prompts == null:
		return
	if pad_sheet:
		PadHud.fill_prompts(pad_prompts, [["B", "Close"], ["LT RT", "Other character"]])
	else:
		PadHud.fill_prompts(pad_prompts, [["A", "Enter"], ["X", "Character & bag"], ["Y", "Party"],
			["MENU", "Game Options"], ["B", "Quit to title"]])


func _refresh_pad_party() -> void:
	if pad_party == null or not is_instance_valid(pad_party):
		return
	UI.clear(pad_party)
	for i in Game.party.size():
		var c: Dictionary = Game.party[i]
		pad_party.add_child(PadHud.card(c, i == Game.active, PadHud.hp_line(c), PadHud.DIM, _switch_to.bind(i)))
	PadHud.center_cards(pad_party)


## X: character sheet and bag in (B closes).
func _pad_toggle_sheet() -> void:
	pad_sheet = not pad_sheet
	city_grid.get_parent().visible = not pad_sheet
	pad_prompts.visible = not pad_sheet
	if pad_sheet:
		pad_sheet_ui.open()
	else:
		pad_sheet_ui.close()
		var f := pad_first()
		if f != null:
			f.grab_focus()
	_pad_prompts()


## The controller's buttons that main.gd does not take: X (sheet), B (close sheet / exit), LT/RT (character).
var _trig := {}


func _pad_town_input(event: InputEvent) -> bool:
	var mo := event as InputEventJoypadMotion
	if mo != null and mo.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		if absf(mo.axis_value) < 0.5:
			_trig[mo.axis] = false
			return false
		if bool(_trig.get(mo.axis, false)):
			return true
		_trig[mo.axis] = true
		var step := -1 if mo.axis == JOY_AXIS_TRIGGER_LEFT else 1
		# A building with categories (the store's Buy tab) uses LT/RT for them.
		if has_popup() and _popup.has_meta("pad_building") \
				and (_popup.get_meta("pad_building") as PadBuilding).step_cat(step):
			return true
		pad_step_char(step)
		return true
	var b := event as InputEventJoypadButton
	if b != null and b.pressed and has_popup() and b.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER] \
			and _popup.has_method("pad_tab"):
		_popup.call("pad_tab", -1 if b.button_index == JOY_BUTTON_LEFT_SHOULDER else 1)
		return true
	if b == null or not b.pressed or has_popup():
		return false
	if pad_sheet and pad_sheet_ui.busy():
		return false
	# X opens the sheet (in the sheet X is buffer, so it is closed with B).
	if (pad_sheet and b.button_index == JOY_BUTTON_B) or (not pad_sheet and b.button_index == JOY_BUTTON_X):
		_pad_toggle_sheet()
		return true
	if pad_sheet and pad_sheet_ui.handle(event):
		return true
	if b.button_index == JOY_BUTTON_B and not pad_sheet:
		_ask_quit()
		return true
	if b.button_index == JOY_BUTTON_Y and not pad_sheet:
		_pad_join()
		return true
	return false


## "LT Prev" and "RT Next" at the ends of the party strip (hidden while LT/RT do something else).
func pad_strip_sides(on: bool) -> void:
	if pad_party == null or not is_instance_valid(pad_party):
		return
	for c in pad_party.get_parent().get_children():
		if c != pad_party:
			(c as Control).modulate.a = 1.0 if on else 0.0


## The next/previous character, also inside a building or the character sheet.
func pad_step_char(step: int) -> void:
	if Game.party.size() < 2:
		return
	_switch_to(posmod(Game.active + step, Game.party.size()))
	if has_popup():
		if _popup.has_meta("pad_building"):
			if _popup.has_method("_refresh"):
				_popup.call("_refresh")
			(_popup.get_meta("pad_building") as PadBuilding).refresh()
		elif _popup.has_method("_refresh"):
			_popup.call("_refresh")
		elif _popup.has_method("_draw"):
			_popup.call("_draw")
		return
	if pad_sheet:
		pad_sheet_ui.refresh()
		pad_sheet_ui.focus_first()


## Y: the Party menu with a controller: Join (characters in town, the password on the on-screen keyboard) and Leave.
func _pad_join() -> void:
	var pj := PadJoin.make(Game.joinable(), _pad_join_one, close_popup.bind(""), false)
	pj.names_fn = Game.joinable
	pj.on_leave = _pad_leave_one
	pj.empty_text = "Der er ingen andre karakterer i byen, som kan slutte sig til."
	open_popup(pj)


func _pad_leave_one(i: int) -> String:
	if Game.party.size() <= 1 or i >= Game.party.size():
		return Lang.t("Brug Afslut for at forlade spillet med den sidste karakter.")
	var nm := String(Game.party[i]["name"])
	Game.leave(i)
	Game.active = clampi(Game.active, 0, Game.party.size() - 1)
	_refresh()
	return Lang.t("%s forlader gruppen.") % nm


func _pad_join_one(nm: String, pw: String) -> String:
	if Game.party.size() >= Game.MAX_PARTY:
		return Lang.t("Gruppen er fuld.")
	var m := Game.join(nm, pw)
	say(m)
	if Game.in_party(nm):
		_refresh()
	return m


## main.gd: rebuild the town in the other layout; an open building is opened again.
func relayout() -> void:
	var bld := ""
	if has_popup() and _popup != null and _popup.has_meta("popup"):
		bld = String(_popup.get_meta("popup"))
	UI.crossfade(get_tree())
	Game.goto.call_deferred("town", {"redraw": true, "reopen": bld})


func can_relayout() -> bool:
	return not pad_sheet and not has_popup()


## The controller starts on the General Store.
func pad_first() -> Control:
	if has_popup():
		return Pad.first_focusable(_popup)
	if pad_sheet:
		return pad_sheet_ui.first_focus()
	return Pad.first_focusable(city_grid) if city_grid != null else null


# --- Buildings as popup windows ---------------------------------------------------

var _popup: Control = null
var _popup_holder: Control = null


func has_popup() -> bool:
	return _popup_holder != null and is_instance_valid(_popup_holder)


## Open a building (a screen like the store) as movable windows on top of the town.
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
	# The town is seen behind it, but cannot be used while the building is open.
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.22)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.add_child(shade)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The same surface as the town's windows (below the toolbar), so the windows fit on top of each other.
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
	if pad_mode and pad_prompts != null:
		pad_prompts.visible = not pad_sheet
	pad_strip_sides(true)
	_popup_holder = null
	_popup = null
	_lock_town_focus(false)
	sheets.char_win.visible = true
	sheets.obj_win.visible = true
	_refresh()
	if msg != "":
		say(msg)


var _focus_saved := {}


## While a building is open, the controller cannot highlight anything in the town behind it.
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
	if pad_mode:
		_pad_popup(p)
		return
	var name_key := String(p.get_meta("popup", "bld"))
	for ch in p.get_children():
		if ch is Control and (ch as Control).has_meta("desktop"):
			ch.queue_free()
	# The building's own character/item windows start where the town's are.
	var ps = p.get("sheets")
	if ps != null:
		for pair in [[ps.char_win, sheets.char_win, "char"], [ps.obj_win, sheets.obj_win, "objects"]]:
			var pw: Control = pair[0]
			if pw != null and is_instance_valid(pw) and pw.is_inside_tree():
				# Each building remembers itself where its character/item window is.
				WinLayout.manage_like(pw, pair[1], "town", "bld_%s_%s" % [name_key, pair[2]])
				(pair[1] as Control).visible = false
	# The building's main window: an ordinary BaseScreen window, or a centered window.
	var bw = p.get("win")
	if bw is PanelContainer:
		UI.place(bw, 0.16, 0.08, 0.84, 0.92)
		WinLayout.manage(bw, "town", "bld_" + name_key)
		return
	for ch in p.get_children():
		if ch is CenterContainer and ch.get_child_count() > 0 and ch.get_child(0) is PanelContainer:
			_uncenter.call_deferred(p, ch, name_key)
			return


## The controller layout: the building fills the screen above the party strip, with its own background
## (own_art/ui/pad/bld_<name>.png, otherwise the town dimmed), without the small character windows, and with
## the controller's buttons at the bottom. The building can add buttons itself with pad_prompts().
const PAD_BLD_PIC := {"shop": "bld_store"}
const PAD_BLD_INFO := {"shop": ["General Store", "store"], "guild": ["Guilds", "guilds"], "bank": ["Bank", "bank"],
	"confine": ["Confinement", "confine"], "join": ["Party", ""], "seer": ["Seer", "seer"], "temple": ["Morgue", "morgue"],
	"tavern": ["Tavern", "tavern"]}
var _pad_bld_prompts: HBoxContainer


func _pad_popup(p: Control) -> void:
	var name_key := String(p.get_meta("popup", "bld"))
	var holder := _popup_holder
	var shade: ColorRect = holder.get_child(0)
	shade.anchor_bottom = 1.0 - PAD_STRIP
	shade.color = Color(0, 0, 0, 0.82)
	var bg := PadHud.tex(String(PAD_BLD_PIC.get(name_key, "bld_" + name_key)))
	if bg != null:
		var tr := TextureRect.new()
		tr.texture = bg
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.modulate = Color(0.7, 0.7, 0.7)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.add_child(tr)
	p.offset_top = 0
	p.anchor_bottom = 1.0 - PAD_STRIP - 0.075
	pad_prompts.visible = false
	for ch in p.get_children():
		if ch is Control and (ch as Control).has_meta("desktop"):
			ch.queue_free()
	var ps = p.get("sheets")
	if ps != null:
		for w in [ps.char_win, ps.obj_win]:
			if w != null and is_instance_valid(w):
				(w as Control).visible = false
	var main_w: Control = null
	for prop in ["win", "store_win"]:
		var w = p.get(prop)
		if w is PanelContainer:
			main_w = w
	# Buildings with their own controller content (pad_tabs): the shared controller screen.
	if p.has_method("pad_tabs"):
		for ch in p.get_children():
			if ch is Control:
				(ch as Control).visible = false
				ch.set_meta("pad_hidden", true)
		var info: Array = PAD_BLD_INFO.get(name_key, [name_key.capitalize(), ""])
		var pb := PadBuilding.new()
		p.add_child(pb)
		pb.setup(p, String(info[0]), String(info[1]))
		p.set_meta("pad_building", pb)
		p.anchor_bottom = 1.0 - PAD_STRIP
		return
	if main_w != null:
		UI.place(main_w, 0.05, 0.03, 0.95, 1.0)
	else:
		for ch in p.get_children():
			if ch is CenterContainer:
				(ch as Control).anchor_left = 0.0
				(ch as Control).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The buttons at the bottom, right above the strip.
	var chip := PadHud.chip()
	chip.anchor_left = 0.5
	chip.anchor_right = 0.5
	chip.anchor_top = 1.0 - PAD_STRIP - 0.065
	chip.anchor_bottom = 1.0 - PAD_STRIP - 0.01
	chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.add_child(chip)
	_pad_bld_prompts = UI.hbox(18)
	chip.add_child(_pad_bld_prompts)
	_pad_popup_prompts()


func _pad_popup_prompts() -> void:
	if _pad_bld_prompts == null or not is_instance_valid(_pad_bld_prompts) or not has_popup():
		return
	var list := [["A", "Choose"]]
	if _popup.has_method("pad_prompts"):
		list += _popup.call("pad_prompts")
	if Game.party.size() > 1:
		list.append(["LT RT", "Other character"])
	list.append(["B", "Leave"])
	UI.clear(_pad_bld_prompts)
	for e in list:
		var row := UI.hbox(5)
		for k in String(e[0]).split(" "):
			row.add_child(PadHud.glyph(k, 14))
		var l := UI.label(String(e[1]), 14, PadHud.TEXT)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(l)
		_pad_bld_prompts.add_child(row)


## A centered window is lifted out of its CenterContainer, so it can be moved and dragged.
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
	var t := Lang.msg(text)
	if pad_mode:
		# Dark text cannot be read on the dark background.
		t = t.replace("#000080", "#e0c070").replace("#606060", "#a09070")
	log_label.append_text(t + "\n")
	Sound.ding()


func _building(grid: GridContainer, pic: String, title: String, screen: String, key: String) -> void:
	var cb: Callable = _enter_dungeon
	if screen != "":
		cb = func(): Game.goto(screen, {})
	grid.add_child(UI.picture_button(MordorPics.ui_texture(pic), title, cb, _bsize(), key))


## With the Tavern there are 9 buildings in 5 columns, so the pictures get a little smaller.
func _bsize() -> Vector2:
	return Vector2(118, 86) if Tavern.enabled() else Vector2(138, 100)


## The town's other keys as in the original (fn1521): Alt+1-4 changes character, n = next,
## a = ask to join, Alt+L = leave the party, Alt+P = pool the party's gold,
## q = back to the main menu, F1 = help, the F keys and Ctrl+letter = tabs.
func _input(event: InputEvent) -> void:
	if pad_mode and (event is InputEventJoypadButton or event is InputEventJoypadMotion) \
			and not get_viewport().gui_get_focus_owner() is LineEdit:
		if _pad_town_input(event):
			get_viewport().set_input_as_handled()
			return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	# An open building has its own keys; Esc closes it.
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


## Alt+P: the whole party's gold is pooled with the active character.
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


## Exit and q ask first, like the original's "Exit to Main Menu?".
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


# --- Update -------------------------------------------------------------

func _cur() -> Dictionary:
	return Game.active_char()


func _refresh() -> void:
	Game.active = clampi(Game.active, 0, maxi(0, Game.party.size() - 1))
	sheets.refresh()
	_refresh_rest()


func _refresh_rest() -> void:
	if pad_sheet_ui != null:
		pad_sheet_ui.update()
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
	if pad_mode:
		_refresh_pad_party()
		return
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
		ItemDrag.make_party_name(nb, i, say, func():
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


## Game Options in town: a language change redraws the town; Modern UI cross-fades.
func open_options() -> void:
	var d := OptionsDialog.open(self, true, func(): Game.goto("town", {}))
	d.on_ui = func(on: bool):
		if on != Display.modern:
			toggle_modern()


## F8 (main.gd): switch between Modern UI and the original's look; the town is redrawn.
## If a building is open (for example the store), it is also redrawn and opened again.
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


## Party Options: what the character does by default when a fight begins.
func _party_options() -> void:
	UI.clear(party_extra)
	var c := _cur()
	if not c.has("name"):
		return
	party_extra.add_child(UI.label("Default:", 13))
	# Combat Setting can also be a spell, which is then cast every round (the same choice as the combat choice under X).
	var modes := CastMenu.combat_settings(c)
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	for m in ["Nothing", "Fight", "Defend"]:
		opt.add_item(m)
	for dm in modes.slice(3):
		opt.add_item("Spell - %s" % DB.SPELLS[String(dm).substr(6)]["name"])
	opt.select(maxi(0, modes.find(String(c.get("default_mode", "fight")))))
	opt.item_selected.connect(func(i: int):
		c["default_mode"] = modes[i]
		Game.save_game()
		_refresh_party())
	party_extra.add_child(opt)
	party_extra.add_child(UI.button("OK", func(): UI.clear(party_extra)))


## Other characters in town can join (with their password), as in the original.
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
	pw.placeholder_text = Lang.t("Adgangskode")
	pw.custom_minimum_size.x = 80
	party_extra.add_child(pw)
	party_extra.add_child(UI.button("Join", func():
		say(Game.join(String(names[opt.selected]), pw.text))
		UI.clear(party_extra)
		_refresh()))


func _leave() -> void:
	if Game.party.size() <= 1:
		say(Lang.t("Brug Afslut for at forlade spillet med den sidste karakter."))
		return
	var nm := String(_cur()["name"])
	Game.leave(Game.active)
	say(Lang.t("%s forlader gruppen.") % nm)
	_refresh()


# --- Toolbar ---------------------------------------------------------------

func _help() -> void:
	say(Lang.t("[color=#000080]Taster i dybet: pile = gå, F = kæmp, G = forsvar (i kamp), Mellemrum = stop/trapper, ")
		+ Lang.t("O = åbn kiste, 1-4/klik på monster = monstergruppe, Shift+1-0 = buffere, N = næste karakter, ")
		+ Lang.t("P/L = saml lig op/læg fra, J = lad monstre slutte sig til.[/color]"))
	say(Lang.t("[color=#000080]Taster i byen: Alt + det understregede bogstav = bygning eller knap, Alt+1-4 = vælg karakter, ")
		+ Lang.t("N = næste karakter, A = bed om at slutte sig til, Alt+L = forlad gruppen, Alt+P = saml guldet, Q = hovedmenu, ")
		+ Lang.t("F2/F3/F4/F6/F7/F9 eller Ctrl+L/S/R/C/G/B/M = faneblade, Ctrl+I/P/O = Ting/Besværgelser/Ledsagere.[/color]"))
	say("[color=#000080]Controller: D-pad/stick = move (town: select), A = Fight / open chest / stairs (town: choose), B = Stop / back, X = Cast spell / use item, Y = Defend / pick up body, LB/RB = strafe (town: switch character), LT = next monster group, RT = next character, Back/View = large map, Start = Game Options.[/color]")


func _exp_info() -> void:
	var c := _cur()
	if not c.has("name"):
		return
	say(Lang.t("%s: %s erfaring. Næste niveau i %s kræver %s erfaring og %s guld.%s") % [c["name"],
		Game.fmt(int(c["xp"])), DB.GUILDS[c["guild"]]["name"], Game.fmt(Game.xp_needed(c)), Game.fmt(Game.level_fee(c)),
		(" Quest: " + Game.quest_text(c)) if Game.quest_text(c) != "" else ""])


func _save() -> void:
	Game.save_game()
	say(Lang.t("Gemt."))


func _enter_dungeon() -> void:
	if Game.party_dead():
		say(Lang.t("[color=#a00000]Ingen i gruppen er i live. Besøg lighuset.[/color]"))
		return
	if Game.party_unarmed():
		_ask_unarmed()
		return
	_go_to_dungeon()


var _unarmed_dlg: ConfirmationDialog


## Nobody has a weapon equipped: ask first, for without one the characters cannot fight.
func _ask_unarmed() -> void:
	if is_instance_valid(_unarmed_dlg):
		return
	var d := ConfirmationDialog.new()
	_unarmed_dlg = d
	d.title = Lang.t("Intet våben")
	d.dialog_text = Lang.t("Ingen i gruppen har et våben på sig.\nEr I sikre på, at I vil gå ned i dybet?")
	d.ok_button_text = Lang.t("Ja")
	d.cancel_button_text = Lang.t("Nej")
	d.confirmed.connect(_go_to_dungeon)
	d.canceled.connect(d.queue_free)
	add_child(d)
	UI.popup_dialog(d)


func _go_to_dungeon() -> void:
	Game.depth = 1
	Game.pos = Vector2i(1, 1)
	Game.facing = 1
	Game.goto("dungeon", {"arrive": true, "from_town": true, "enter_room": true,
		"msg": Lang.t("Du stiger ned ad trapperne til første niveau.")})


func _quit_to_title() -> void:
	Game.end_session()
	Game.goto("title", {})

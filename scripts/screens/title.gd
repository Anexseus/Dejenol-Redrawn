extends Control
## The main menu as in the original: the picture with the four portraits and the buttons
## Create/Load (or Run/Unload/Exchange/Change Password/Delete when a character
## is loaded), Character List, Hall of Records, HelpLesson, Options, Exit, About.

const S := 1.25  # the menu picture is 600x400; it is shown enlarged

var start_msg := ""
var menu: PanelContainer
var overlay: CenterContainer
var dialog: PanelContainer
var dbox: VBoxContainer
var dlg_msg: Label
var char_list: ItemList
var names_shown: Array = []
var pw_edit: LineEdit
var confirm_delete := false
var pic_thread: Thread
# options
var mordor_status: Label
## The tabs in Options with mouse and keyboard (null when the window is not open).
var opt_tabs: OptionTabs
const BUILD := "dev"
var path_edit: LineEdit
## The publisher's page for Mordor 1.1 (buy the full game) and its direct link to the free demo.
const MORDOR_PAGE_URL := "https://www.decklinsdemise.com/mordor.htm"
const MORDOR_DEMO_URL := "https://www.decklinsdomain.info/DsD/mordor1/MordorDemoSetup.exe"

## Buttons that need Mordor 1.1 data (Create, Load, Run, Exchange). Without the data the
## game cannot be played: there is no other game behind it.
var play_btns: Array = []
# create
var name_edit: LineEdit
var race_opt: OptionButton
var align_opt: OptionButton
var gender_opt: OptionButton
var portrait_idx := MordorPics.RACE_FIRST + 3
var portrait_rect: TextureRect
var stats_box: VBoxContainer
var guild_box: VBoxContainer
var points_lbl: Label
var pw1: LineEdit
var pw2: LineEdit
var base_stats: Dictionary = {}
var points_left := 0
var ex_a := ""
var ex_b := ""


## The main menu's buttons in order (for the controller menu): {text, cb, btn}.
var _entries: Array = []
## The controller version of the main menu and Options (UI.pad_ui).
var pad_opts: PadOptions
var pad_create: PadCreate
var pad_pick: PadJoin   # Load Character / Character List with a controller
var reopen_options := false
var dlg_name := ""   # the title of the open dialog ("" = none)


func setup(args: Dictionary) -> void:
	start_msg = String(args.get("msg", ""))
	reopen_options = bool(args.get("options", false))


func _ready() -> void:
	Game.load_roster()
	Game.party = []
	Game.restore_loaded()
	if not Game.roster.has(Game.loaded):
		Game.loaded = ""
	elif Game.loaded_verified:
		Game.remember_loaded(Game.loaded)
	add_child(UI.desktop())

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(cc)
	# The build date in the bottom corner, so you can see which version is running.
	var bl := UI.label("v%s · Build %s" % [Updater.VERSION, BUILD], 11, Color(0.2, 0.2, 0.2))
	bl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bl.offset_left = -280
	bl.offset_top = -22
	bl.offset_right = -8
	bl.offset_bottom = -4
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(bl)
	menu = PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = UI.FACE
	frame.border_color = Color(0.9, 0.9, 0.9)
	frame.set_border_width_all(2)
	menu.add_theme_stylebox_override("panel", UI.skin_box("window", [24, 24, 24, 24], [8, 8, 8, 8]) if UI.skinned else frame)
	cc.add_child(menu)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(600, 400) * S
	menu.add_child(stage)
	var art := MordorPics.ui_texture("menu")
	if art != null:
		var tr := TextureRect.new()
		tr.texture = art
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.add_child(tr)
	# Logoet midt for oven
	var logo := PanelContainer.new()
	var lb := StyleBoxFlat.new()
	lb.bg_color = Color(0.93, 0.93, 0.93)
	logo.add_theme_stylebox_override("panel", UI.skin_box("titlebar", [12, 4, 12, 4], [0, 0, 0, 0]) if UI.skinned else lb)
	logo.position = Vector2(182, 24) * S
	logo.size = Vector2(233, 52) * S
	stage.add_child(logo)
	var lv := UI.vbox(0)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	logo.add_child(lv)
	var l1 := UI.label("DEJENOL REDRAWN", 20, UI.SKIN_TITLE if UI.skinned else UI.GOLD)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(l1)
	var l2 := UI.label("after Mordor: The Depths of Dejenol", 11, Color(0.95, 0.6, 0.35) if UI.skinned else UI.BAD)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(l2)

	# The buttons stand exactly where they stand in the original.
	play_btns = []
	if Game.loaded == "":
		play_btns.append(_mb(stage, "Create a Character", 177, 127, 247, _show_create))
		var lb2 := _mb(stage, "Load Character", 177, 157, 247, _show_load)
		lb2.set_meta("off", Game.roster.is_empty())
		play_btns.append(lb2)
	else:
		play_btns.append(_mb(stage, "Run \"%s\"" % Game.loaded, 177, 127, 247, _need_pw.bind(_run)))
		_mb(stage, "Unload Character", 177, 157, 247, _unload)
		var eb := _mb(stage, "Exchange Items", 177, 188, 247, _need_pw.bind(_show_exchange))
		eb.set_meta("off", Game.roster.size() < 2)
		play_btns.append(eb)
		_mb(stage, "Change Password", 177, 218, 247, _need_pw.bind(_show_pw))
		_mb(stage, "Delete Character", 177, 249, 247, _need_pw.bind(_show_delete))
	_update_play()
	_mb(stage, "Character List", 28, 187, 118, _show_list)
	_mb(stage, "Hall of Records", 453, 187, 118, _show_records)
	_mb(stage, "Manual", 177, 290, 247, func(): ManualDialog.open(self))
	_mb(stage, "HelpLesson", 177, 327, 119, _show_help)
	_mb(stage, "Options...", 304, 327, 120, _show_options)
	_mb(stage, "Exit", 177, 359, 119, func(): get_tree().quit(), UI.BAD)
	_mb(stage, "About...", 304, 359, 120, _show_about, UI.BAD)

	# Dialogs are shown in the middle of the screen instead of the menu.
	overlay = CenterContainer.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)
	dialog = UI.window("")
	overlay.add_child(dialog)
	dbox = UI.vbox(6)
	UI.window_body(dialog).add_child(dbox)
	if UI.pad_ui:
		_pad_glow()

	_start_update_check()
	if reopen_options:
		_show_options()
	elif not DB.mordor_loaded or start_msg != "":
		_show_options()
		if start_msg != "" and pad_opts != null:
			pad_opts._msg = start_msg
		elif start_msg != "" and is_instance_valid(mordor_status):
			if opt_tabs != null:
				opt_tabs.select("data")
			mordor_status.text = start_msg
			mordor_status.add_theme_color_override("font_color", UI.GOOD)


func _mb(stage: Control, text: String, x: float, y: float, w: float, cb: Callable,
		col: Color = UI.GOLD) -> Button:
	var b := UI.button(text, cb)
	b.position = Vector2(x, y) * S
	b.size = Vector2(w, 25) * S
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 15)
	if UI.skinned:
		# Fantasy UI: dark brown text on the wooden buttons, muted dark red for Exit/About.
		col = UI.SKIN_RED if col == UI.BAD else UI.SKIN_TEXT
	for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(cn, col)
	stage.add_child(b)
	_entries.append({"text": text, "cb": cb, "btn": b})
	return b


# --- Dialogs -------------------------------------------------------------

func _open_dialog(title: String, width: int = 460) -> void:
	dlg_name = title
	UI.set_window_title(dialog, title)
	UI.clear(dbox)
	dbox.custom_minimum_size.x = width
	menu.visible = false
	overlay.visible = true
	# Controller: the marker must not wander from the dialog to the update button in the corner.
	if UI.pad_ui and is_instance_valid(upd_notice):
		upd_notice.visible = false
	confirm_delete = false
	dlg_msg = UI.wrap_label("", 14, UI.BAD)
	dialog.reset_size()


func _close() -> void:
	if not ex_undo.is_empty():
		_ex_restore()
	overlay.visible = false
	dialog.visible = true
	if pad_create != null:
		pad_create.queue_free()
		pad_create = null
	if pad_pick != null and is_instance_valid(pad_pick):
		pad_pick.queue_free()
	pad_pick = null
	menu.visible = true
	if is_instance_valid(upd_notice):
		upd_notice.visible = true
	dlg_name = ""
	_refocus()


## Esc closes the open window (Options, Hall of Records etc.), like the Exit/OK button.
func _unhandled_input(event: InputEvent) -> void:
	# Controller: B is "Later" in the update window.
	var jb := event as InputEventJoypadButton
	if jb != null and jb.pressed and jb.button_index == JOY_BUTTON_B and overlay.visible and _in_update():
		get_viewport().set_input_as_handled()
		_cancel_update()
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or k.keycode != KEY_ESCAPE or not overlay.visible:
		return
	get_viewport().set_input_as_handled()
	if _in_update():
		_cancel_update()
	else:
		_close()


func _in_update() -> bool:
	return dlg_name == Updater._t("Update", "Opdatering")


## F8 (main.gd): switch between Modern UI and the original's look; the main menu is rebuilt.
## If Options is open, it is opened again. Other dialogs (for example Create a Character) are left alone,
## so nothing typed is lost.
func toggle_modern() -> void:
	var in_options := overlay.visible and dlg_name == "Options"
	if overlay.visible and not in_options:
		return
	UI.crossfade(get_tree())
	Display.set_modern(not Display.modern)
	Game.goto.call_deferred("title", {"options": in_options})


func _buttons(list: Array) -> void:
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	dbox.add_child(row)
	for b in list:
		row.add_child(UI.button(b[0], b[1], 110))


func _char_picker(with_pw: bool) -> void:
	char_list = ItemList.new()
	char_list.custom_minimum_size = Vector2(440, 190)
	names_shown = []
	var names := Game.roster.keys()
	names.sort()
	for nm in names:
		var c: Dictionary = Game.roster[nm]
		char_list.add_item("%s (Level %d %s) – %s" % [nm, int(c["level"]), DB.GUILDS[c["guild"]]["name"],
			Game.where_text(c)])
		names_shown.append(nm)
	if not names_shown.is_empty():
		char_list.select(0)
	dbox.add_child(char_list)
	if with_pw:
		pw_edit = _pw(Lang.t("Adgangskode (tom, hvis ingen)"))
		dbox.add_child(pw_edit)


func _pw(hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.secret = true
	e.placeholder_text = hint
	return e


func _picked() -> String:
	var sel := char_list.get_selected_items()
	if sel.is_empty():
		return ""
	return String(names_shown[sel[0]])


## Controller: Load Character and Character List as a list with portraits (PadJoin); the password is typed
## on the on-screen keyboard.
func _pad_pick(title: String, action: String, pick: Callable) -> void:
	dialog.visible = false
	var names := Game.roster.keys()
	names.sort()
	pad_pick = PadJoin.make(names, pick, _close, true)
	pad_pick.title_text = title
	pad_pick.action_text = action
	pad_pick.empty_text = "Ingen karakterer endnu."
	pad_pick.z_index = 0
	add_child(pad_pick)


func _pad_load_one(nm: String, pw: String) -> String:
	if not Game.check_pw(Game.roster[nm], pw):
		return "Incorrect Password!"
	Game.loaded = nm
	Game.loaded_verified = true
	Game.remember_loaded(nm)
	Game.goto("title", {})
	return ""


func _show_list() -> void:
	_open_dialog("Character List")
	if UI.pad_ui:
		_pad_pick("Character List", "", Callable())
		return
	dbox.add_child(UI.label("Characters: %d" % Game.roster.size(), 14))
	_char_picker(false)
	_buttons([["Exit", _close]])


func _show_load() -> void:
	if not DB.mordor_loaded:
		_show_options()
		return
	_open_dialog("Load Character")
	if UI.pad_ui:
		_pad_pick("Load Character", "Load", _pad_load_one)
		return
	dbox.add_child(UI.label("Load which character?", 14))
	_char_picker(true)
	dbox.add_child(dlg_msg)
	_buttons([["OK", _load_picked], ["Cancel", _close]])


func _load_picked() -> void:
	var nm := _picked()
	if nm == "":
		return
	if not Game.check_pw(Game.roster[nm], pw_edit.text):
		dlg_msg.text = "Incorrect Password!"
		return
	Game.loaded = nm
	Game.loaded_verified = true
	Game.remember_loaded(nm)
	Game.goto("title", {})


func _unload() -> void:
	Game.loaded = ""
	Game.loaded_verified = false
	Game.remember_loaded("")
	Game.goto("title", {})


## The remembered character from last time: if it has a password, it must be typed before you go on.
func _need_pw(then: Callable) -> void:
	var c: Dictionary = Game.roster.get(Game.loaded, {})
	if Game.loaded_verified or String(c.get("pw", "")) == "":
		Game.loaded_verified = true
		then.call()
		return
	_open_dialog("Password")
	dbox.add_child(UI.label("Password for \"%s\":" % Game.loaded, 14))
	var e := _pw("")
	dbox.add_child(e)
	dbox.add_child(dlg_msg)
	var ok := func():
		if not Game.check_pw(Game.roster[Game.loaded], e.text):
			dlg_msg.text = "Incorrect Password!"
			e.select_all()
			return
		Game.loaded_verified = true
		_close()
		then.call()
	e.text_submitted.connect(func(_t): ok.call())
	_buttons([["OK", ok], ["Cancel", _close]])
	e.grab_focus.call_deferred()


func _run() -> void:
	if not DB.mordor_loaded:
		_show_options()
		return
	var nm := Game.loaded
	# Remember the character for the next time the game starts (also if it was loaded before this feature existed).
	Game.remember_loaded(nm)
	var c: Dictionary = Game.roster[nm]
	if c["alive"]:
		Game.start_session(nm)
		if Game.depth > 0:
			Game.goto("dungeon", {"msg": Lang.t("%s fortsætter i dybet.") % nm})
		else:
			Game.goto("town", {})
		return
	# Someone else has paid for a resurrection: the dead one must say yes themselves (sub0930, fn16B5).
	if not Game.pending_raise(c).is_empty():
		_open_dialog("RAISE")
		dbox.add_child(UI.wrap_label(Game.raise_offer_text(c), 15))
		var res := UI.wrap_label("", 14, UI.GOOD)
		dbox.add_child(res)
		_buttons([["Yes", func():
			var txt := Game.answer_raise(c, true)
			if c["alive"]:
				Sound.play("RAISE")
			_open_dialog("RAISE")
			dbox.add_child(UI.wrap_label(txt, 14, UI.GOOD if c["alive"] else UI.BAD))
			_buttons([["OK", func():
				_close()
				_run()]])], ["No", func():
			Game.answer_raise(c, false)
			_close()
			_run()]])
		return
	# Dead: wait for rescue, or visit the morgue if the body is there.
	_open_dialog("You are Dead")
	dbox.add_child(UI.label(Game.death_text(c), 15, UI.BAD))
	# Pulled into rock: nothing to wait for and no morgue (MAINMOD2.BAS:3050-3055).
	if Game.death_cause(c) == "rock":
		dbox.add_child(UI.wrap_label("You are Dead.  You must be summoned out of the Rock before you can be resurrected.", 14))
		_buttons([["Cancel", _close]])
		return
	dbox.add_child(UI.wrap_label("You are Dead. You may be resurrected by the morgue or a character, "
		+ "wait for rescue, or run another character.", 14))
	var info := UI.wrap_label("", 14, UI.GOOD)
	dbox.add_child(info)
	if int(c["loc"][0]) > 0:
		dbox.add_child(UI.label(Lang.t("Liget ligger på niveau %d.") % int(c["loc"][0]), 13, UI.DIM))
		_buttons([["Wait for Rescue", func():
			if int(c["loc"][0]) == 0:
				return
			var days := Game.wait_for_rescue(nm)
			info.text = Lang.t("Du blev fundet efter %d dag(e)! %s Tryk Kør igen for at besøge lighuset.") % [
				days, Lang.msg(String(c.get("last_age_msg", "")))]], ["Cancel", _close]])
	else:
		_buttons([["Visit the Morgue", func():
			Game.start_session(nm)
			Game.goto("temple", {})], ["Cancel", _close]])


func _show_delete() -> void:
	_open_dialog("Delete Character")
	dbox.add_child(UI.wrap_label(Lang.t("Slet \"%s\" for altid? Tryk Slet to gange.") % Game.loaded, 14))
	dbox.add_child(dlg_msg)
	_buttons([["Delete", func():
		if not confirm_delete:
			confirm_delete = true
			dlg_msg.text = Lang.t("Er du sikker? Tryk Slet igen.")
			return
		Game.delete_character(Game.loaded)
		Game.loaded = ""
		Game.loaded_verified = false
		Game.remember_loaded("")
		Game.goto("title", {})], ["Cancel", _close]])


func _show_pw() -> void:
	_open_dialog("Change Password")
	dbox.add_child(UI.label(Lang.t("Ny adgangskode for \"%s\" (tom = ingen adgangskode):") % Game.loaded, 14))
	var n1 := _pw("Please enter Password")
	var n2 := _pw("Please re-enter Password")
	dbox.add_child(n1)
	dbox.add_child(n2)
	dbox.add_child(dlg_msg)
	_buttons([["OK", func():
		if n1.text != n2.text:
			dlg_msg.text = "Passwords don't match!"
			return
		Game.roster[Game.loaded]["pw"] = Game.pw_hash(n1.text)
		Game.save_roster()
		_close()], ["Cancel", _close]])


func _show_help() -> void:
	_open_dialog("HelpLesson", 620)
	dbox.add_child(UI.label("Dejenol Redrawn – HelpLesson", 20, Color(0.0, 0.2, 1.0)))
	var txt := (Lang.t("Lav en karakter med Opret en karakter, hent den med Hent karakter, og tryk Kør.\n\n")
		+ Lang.t("Byen: Butikken (køb, sælg, identificér, fjern forbandelser), Lighuset (genopliv, redningsfolk), ")
		+ Lang.t("Laug (niveauer, opgaver, nye laug), Fangehullet, Seeren og Banken.\n\n")
		+ (_help_pad() if UI.pad_ui else _help_keys())
		+ Lang.t("Dør du, er der intet gemt spil at gå tilbage til: vent på redning, hyr redningsfolk i ")
		+ Lang.t("lighuset, eller hent liget med en anden karakter."))
	dbox.add_child(UI.wrap_label(txt, 14))
	_buttons([["Exit", _close]])


func _help_pad() -> String:
	return (Lang.t("Dybet: D-pad = gå/drej, LB/RB = sidelæns, A = trapper, åbn kiste og angrib, B = stop, Y = forsvar (i kamp) ")
		+ Lang.t("eller saml lig op og læg det fra, X = besværgelser og ting, venstre pind = buffer-hjulet, LT = vælg monstergruppe (i kamp), ")
		+ Lang.t("LT/RT = skift karakter, L3 = karakter og taske, R3 = lad andre slutte sig til.\n\n"))


func _help_keys() -> String:
	return (Lang.t("Dybet: piletaster = gå/drej, T eller Mellemrum = trapper, F = kæmp, G = forsvar (i kamp), ")
		+ Lang.t("Mellemrum = stop (i kamp), O = åbn kiste, 1-4 eller klik på et monster = vælg monstergruppe, Shift+1-0 = buffere, ")
		+ Lang.t("N = næste karakter, P = saml lig op, L = læg lig fra, J = lad monstre slutte sig til.\n\n"))


func _show_about() -> void:
	_open_dialog("About")
	dbox.add_child(UI.wrap_label(Lang.t("Dejenol Redrawn er en hjemmelavet genskabelse i Godot af ")
		+ Lang.t("Mordor: The Depths of Dejenol (David Allen, 1995). Monstre, ting, kort, grafik og ")
		+ Lang.t("lyd læses fra din egen kopi af originalen."), 14))
	_buttons([["OK", _close]])


# --- Options ---------------------------------------------------------------

func _show_options(classic: bool = false) -> void:
	if UI.pad_ui and not classic:
		_show_pad_options()
		return
	_open_dialog("Options", 760)
	# The same tabs as the controller's Options (PadOptions), plus Mordor data, which can only be chosen here.
	var tabs := OptionTabs.make("title")
	opt_tabs = tabs
	dbox.add_child(tabs)
	var g1 := UI.group("Music Settings")
	tabs.add_page("sound", Lang.t("Lyd")).add_child(g1)
	var b1 := UI.group_body(g1)
	b1.add_child(_slider("Music Vol.", Sound.music_volume, Sound.set_music_volume))
	b1.add_child(_check("No Music", not Sound.music_on, func(on: bool):
		Sound.set_music(not on)
		if not on:
			Sound.music("THEME")))
	b1.add_child(_slider("FX Vol.", Sound.sfx_volume, func(v: float):
		Sound.set_sfx_volume(v)
		Sound.play("HIT")))
	b1.add_child(_check("No Sound FX", not Sound.sfx_on, func(on: bool): Sound.set_sfx(not on)))
	b1.add_child(_check("No HELP Sound", not Sound.help_on, func(on: bool): Sound.set_help(not on)))
	b1.add_child(_check("No Message Sound", not Sound.message_on, func(on: bool): Sound.set_message(not on)))

	var gd := UI.group("Display")
	tabs.add_page("display", Lang.t("Skærm")).add_child(gd)
	var bd := UI.group_body(gd)
	var res_pick := OptionButton.new()
	var scr := Display.screen_size()
	for i in Display.SIZES.size():
		var sz: Vector2i = Display.SIZES[i]
		var label := "%d × %d" % [sz.x, sz.y]
		if sz.x == 3840:
			label += " (4K)"
		res_pick.add_item(label)
		# Windows larger than the screen can only be used in fullscreen.
		if sz.x > scr.x or sz.y > scr.y:
			res_pick.set_item_disabled(i, true)
	res_pick.select(Display.size_index())
	res_pick.custom_minimum_size.x = 170
	res_pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	res_pick.item_selected.connect(func(i: int): Display.set_size_index(i))
	bd.add_child(res_pick)
	bd.add_child(_check("Fullscreen", Display.fullscreen, func(on: bool): Display.set_fullscreen(on)))
	# The whole main menu is rebuilt right away, so the change is seen in full (Options opens again).
	var mo := _check("Modern UI", Display.modern, func(on: bool):
		Display.set_modern(on)
		Game.goto.call_deferred("title", {"options": true}))
	mo.tooltip_text = "Parchment windows and wooden buttons, our own town pictures, dungeon textures and monster pictures,\nand the monsters as animated figures in the 3D view. Turn off for the original look.\nTakes full effect when you change screen."
	bd.add_child(mo)
	bd.add_child(Display.immersive_check())
	bd.add_child(Display.pad_layout_row())
	bd.add_child(Display.pad_guide_row())
	var op := _check("Own Pictures (not Mordor II)", Display.own_pics, func(on: bool): Display.set_own_pics(on))
	op.tooltip_text = "Use this mod's own portraits and item icons instead of the Mordor II pictures.\nWithout Mordor II the own pictures are always used. Open windows update when they are redrawn."
	bd.add_child(op)
	var ic := _check("Item Icons in Classic", Display.classic_icons, func(on: bool): Display.set_classic_icons(on))
	ic.tooltip_text = "Show item pictures in the item lists and the store also in the classic look.\nThe original has none. The modern look always shows them. Open lists update when they are redrawn."
	bd.add_child(ic)
	var c3 := _check("Chests in 3D View", Display.chests3d, func(on: bool): Display.set_chests3d(on))
	c3.tooltip_text = "Show chests as boxes on the floor in the dungeon.\nThe chest is always shown in the monster/chest window. Takes effect when you next enter the dungeon."
	bd.add_child(c3)
	var sx := _check("Hit Slash Effect", Display.slash_fx, func(on: bool): Display.set_slash_fx(on))
	sx.tooltip_text = "A glowing slash over the monster figure in the 3D view each time it is hit.\nNot in the original."
	bd.add_child(sx)
	var tp := _check("Touch Controls", Display.touch_pad, func(on: bool): Display.set_touch_pad(on))
	tp.tooltip_text = "Large arrow and Fight buttons in their own window in the dungeon (for phones and tablets).\nTakes effect the next time you enter the dungeon."
	bd.add_child(tp)

	var gp := UI.group(Lang.t("Spil"))
	tabs.add_page("play", Lang.t("Spil")).add_child(gp)
	Display.gameplay_options(UI.group_body(gp))

	# Fixes for bugs in the original (all off by default).
	var gf := UI.group("Original Bugs")
	tabs.add_page("bugs", tr("Original Bugs")).add_child(gf)
	UI.group_body(gf).add_child(Display.bug_fix_checks(2))

	var other := tabs.add_page("other", Lang.t("Andet"))
	var g0 := UI.group("Language / Sprog")
	other.add_child(g0)
	var b0 := UI.group_body(g0)
	var lang_pick := OptionButton.new()
	lang_pick.add_item("English")
	lang_pick.add_item("Dansk")
	lang_pick.select(1 if Lang.lang() == "da" else 0)
	lang_pick.custom_minimum_size.x = 150
	lang_pick.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lang_pick.item_selected.connect(_set_language)
	b0.add_child(lang_pick)
	var gu := UI.group("Updates")
	other.add_child(gu)
	var bu := UI.group_body(gu)
	upd_status = UI.wrap_label("", 13, UI.DIM)
	upd_status.custom_minimum_size.x = 220
	bu.add_child(upd_status)
	var urow := UI.hbox(6)
	bu.add_child(urow)
	upd_btn = UI.button(Updater._t("Check Now", "Tjek nu"), _check_now)
	urow.add_child(upd_btn)
	bu.add_child(_check(Updater._t("Check at Start", "Tjek ved start"), Display.check_updates,
		func(on: bool): Display.set_check_updates(on)))
	# Error log: Godot writes everything (also errors and crashes) in user://logs. The button opens the folder,
	# so the log can be sent along when something goes wrong.
	var lg := UI.button(Updater._t("Open Log Folder", "Åbn logmappen"),
		func(): OS.shell_open(ProjectSettings.globalize_path("user://logs")))
	lg.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bu.add_child(lg)
	_update_upd_status()

	var data := tabs.add_page("data", tr("Mordor Data"))
	var g2 := UI.group("Mordor Data")
	data.add_child(g2)
	var b2 := UI.group_body(g2)
	mordor_status = UI.wrap_label("", 13, UI.DIM)
	b2.add_child(mordor_status)
	var prow := UI.hbox(6)
	b2.add_child(prow)
	path_edit = LineEdit.new()
	path_edit.text = DB.mordor_source if DB.mordor_source != "" else "C:/MORDOR"
	path_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	path_edit.custom_minimum_size.x = 110
	prow.add_child(path_edit)
	prow.add_child(UI.button(Lang.t("Gennemse…"), _browse))
	var sb1 := UI.button("From Installer…", _browse_setup.bind("data"))
	sb1.tooltip_text = "Pick a Mordor installer (e.g. MordorSetup2026.exe or MordorDemoSetup.exe).\nThe game files are unpacked from it without installing anything."
	prow.add_child(sb1)
	var brow := UI.hbox(6)
	b2.add_child(brow)
	brow.add_child(UI.button(Lang.t("Indlæs Mordor-data"), _import))
	# Where to get the original: the demo has the same data files, but only 3 of the 15 levels.
	b2.add_child(UI.wrap_label("Don't have Mordor 1.1? Download the free demo or buy the full game, then pick the downloaded file with \"From Installer\". The demo works, but has only the first 3 of the 15 dungeon levels.", 13, UI.DIM))
	var getrow := UI.hbox(6)
	b2.add_child(getrow)
	var demo_btn := UI.button("Download Free Demo", func(): OS.shell_open(MORDOR_DEMO_URL))
	demo_btn.tooltip_text = MORDOR_DEMO_URL
	getrow.add_child(demo_btn)
	var buy_btn := UI.button("Buy the Full Game…", func(): OS.shell_open(MORDOR_PAGE_URL))
	buy_btn.tooltip_text = MORDOR_PAGE_URL
	getrow.add_child(buy_btn)
	_update_status()
	# Mordor II is optional: the icons for the items and the portraits (Character Sketch).
	var g3 := UI.group("Mordor II Pictures (optional)")
	data.add_child(g3)
	var b3 := UI.group_body(g3)
	m2_status = UI.wrap_label("", 13, UI.DIM)
	b3.add_child(m2_status)
	var mrow := UI.hbox(6)
	b3.add_child(mrow)
	m2_edit = LineEdit.new()
	var found := MordorPics.find_m2()
	m2_edit.text = found if found != "" else String(MordorPics.M2_PATHS[0])
	m2_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mrow.add_child(m2_edit)
	mrow.add_child(UI.button(Lang.t("Gennemse…"), _browse_m2))
	var sb2 := UI.button("From Installer…", _browse_setup.bind("m2"))
	sb2.tooltip_text = "Pick the Mordor II installer (MordorIISetup.exe).\nThe pictures are unpacked from it without installing anything."
	mrow.add_child(sb2)
	var mrow2 := UI.hbox(6)
	b3.add_child(mrow2)
	m2_btn = UI.button("Import Mordor II Pictures", _import_m2)
	mrow2.add_child(m2_btn)
	_update_m2()
	# Without Mordor 1.1 data you cannot play: open directly on the tab where it is chosen.
	if not DB.mordor_loaded:
		tabs.select("data")
	_buttons([["OK", _close]])


func _check(text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(cb)
	return c


# --- Hall of Records -------------------------------------------------------

func _show_records() -> void:
	_open_dialog("Hall of Records", 860)
	var head := UI.label("Records & Masters of Abilities", 20, UI.GOLD)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dbox.add_child(head)
	var cols := UI.hbox(16)
	dbox.add_child(cols)
	var left := [
		["Strongest", "Crashland", 14, "With a %s Strength", func(c): return int(c["str"])],
		["Smartest", "Mager", 15, "With a %s Intelligence", func(c): return int(c["int"])],
		["Wisest", "Theshal", 18, "With a %s Wisdom", func(c): return int(c["wis"])],
		["Healthiest", "Orgal", 14, "With a %s Constitution", func(c): return int(c["con"])],
		["Most Attractive", "Alaya", 15, "With a %s Charisma", func(c): return int(c["cha"])],
		["Quickest", "Nimblefingers", 17, "With a %s Dexterity", func(c): return int(c["dex"])],
	]
	var right := [
		["Most Experienced Explorer", "Crashland", 1322451, "Having %s total experience",
			func(c): return int(c.get("total_xp", c["xp"]))],
		["Wealthiest Explorer", "Nimblefingers", 5466453, "Having a total of %s gold in the Bank",
			func(c): return int(c["bank_gold"])],
		["Master of Fighting", "Morgul", 17, "Having a combined fighting skill of %s",
			func(c): return int(Game.ability(c, Game.FIGHTING)[0])],
		["Master of Magic", "Ge'nal", 6, "Having a spell knowledge & power of %s",
			func(c): return Game.magic_skill(c)],
		["Master of Thieving", "Nimblefingers", 15, "Having a total thieving skill of %s",
			func(c): return int(Game.ability(c, Game.THIEVING)[0])],
	]
	var lp := UI.yellow_panel()
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(lp)
	var lbox := UI.vbox(0)
	lp.add_child(lbox)
	for r in left:
		_record(lbox, r)
	var rp := UI.yellow_panel()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(rp)
	var rbox := UI.vbox(0)
	rp.add_child(rbox)
	# Deadliest Creature Defeated
	var best := ""
	var bx := 0
	for nm in Game.roster:
		if int(Game.roster[nm].get("deadliest_xp", 0)) > bx:
			bx = int(Game.roster[nm]["deadliest_xp"])
			best = String(nm)
	_rec_lines(rbox, "Deadliest Creature Defeated",
		"Set by \"%s\"" % best if best != "" else "No record set yet",
		"Defeated a \"%s\"" % Game.roster[best].get("deadliest", "?") if best != "" else "-")
	for r in right:
		_record(rbox, r)
	_buttons([["Exit", _close]])


func _record(box: VBoxContainer, r: Array) -> void:
	var holder := "Original RecordHolder \"%s\"" % r[1]
	var val := int(r[2])
	for nm in Game.roster:
		var v := int(r[4].call(Game.roster[nm]))
		if v > val:
			val = v
			holder = "\"%s\"" % nm
	_rec_lines(box, String(r[0]), "Set by " + holder, String(r[3]) % _fmt(val))


func _rec_lines(box: VBoxContainer, title: String, a: String, b: String) -> void:
	box.add_child(UI.label(title, 16))
	for t in [a, b]:
		var l := UI.label(t, 14, UI.GOLD)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.clip_text = true
		box.add_child(l)


# --- Exchange Items --------------------------------------------------------
## Swap gold and items between the loaded character and another standing in the same place.
## It is also the only way to get items from a dead character.

func _show_exchange() -> void:
	_open_dialog("Exchange Items")
	dbox.add_child(UI.label("Exchange Items with who?", 14))
	var names := []
	for nm in Game.roster:
		if String(nm) != Game.loaded:
			names.append(String(nm))
	names.sort()
	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	for nm in names:
		opt.add_item(nm)
	dbox.add_child(opt)
	var pw := _pw(Lang.t("Den anden karakters adgangskode"))
	dbox.add_child(pw)
	dbox.add_child(dlg_msg)
	_buttons([["OK", func():
		if names.is_empty():
			return
		var other := String(names[opt.selected])
		if not Game.check_pw(Game.roster[other], pw.text):
			dlg_msg.text = "Incorrect Password!"
			return
		if not _same_place(Game.roster[Game.loaded], Game.roster[other]):
			dlg_msg.text = Lang.t("De to karakterer skal være samme sted.")
			return
		ex_a = Game.loaded
		ex_b = other
		# What the two had before the exchange, so Cancel and Esc can put it back.
		ex_undo = {ex_a: Game.roster[ex_a].duplicate(true), ex_b: Game.roster[ex_b].duplicate(true)}
		_exchange_view()], ["Cancel", _close]])


var ex_note := ""
var ex_undo := {}


## Cancel or Esc in Exchange Items: both characters get back what they had. Nothing was saved yet.
func _ex_restore() -> void:
	for nm in ex_undo:
		if Game.roster.has(nm):
			var c: Dictionary = Game.roster[nm]
			c.clear()
			c.merge(ex_undo[nm])
	ex_undo = {}


func _exchange_view() -> void:
	_open_dialog("Exchange Items", 620)
	if ex_note != "":
		dbox.add_child(UI.label(ex_note, 15, Color(0.85, 0.2, 0.2)))
		ex_note = ""
	var row := UI.hbox(12)
	dbox.add_child(row)
	for pair in [[ex_a, ex_b], [ex_b, ex_a]]:
		var from: Dictionary = Game.roster[pair[0]]
		var col := UI.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UI.label("\"%s\"" % pair[0], 15, UI.GOLD))
		col.add_child(UI.label("Gold: %s" % _fmt(int(from["gold"])), 14))
		var gold_row := UI.hbox(4)
		col.add_child(gold_row)
		var amt := SpinBox.new()
		amt.max_value = maxi(0, int(from["gold"]))
		gold_row.add_child(UI.expand(amt))
		gold_row.add_child(UI.button("Give →", _ex_gold.bind(String(pair[0]), String(pair[1]), amt)))
		var pack: Array = from["bag"]
		for k in pack.size():
			var ib := UI.button("%d. %s →" % [k + 1, Game.item_label_at(from, k).get_slice(" (", 0)],
				_ex_item.bind(String(pair[0]), String(pair[1]), k))
			ib.clip_text = true
			ib.alignment = HORIZONTAL_ALIGNMENT_LEFT
			col.add_child(ib)
		if pack.is_empty():
			col.add_child(UI.label(Lang.t("(ingen ting)"), 13, UI.DIM))
	_buttons([["Save Exchange", func():
		ex_undo = {}
		Game.save_roster()
		_close()], ["Cancel", _close]])


# --- Create Character ------------------------------------------------------

func _show_create() -> void:
	if not DB.mordor_loaded:
		_show_options()
		return
	_open_dialog("Create Character", 700)
	var cols := UI.hbox(14)
	dbox.add_child(cols)
	var left := UI.vbox(4)
	left.custom_minimum_size.x = 210
	cols.add_child(left)
	left.add_child(UI.label("Character Name", 14))
	name_edit = LineEdit.new()
	name_edit.max_length = 16
	left.add_child(name_edit)
	left.add_child(UI.label("Race", 14))
	race_opt = _opt([])
	for r in DB.RACE_ORDER:
		race_opt.add_item(String(DB.RACES[r]["name"]))
	left.add_child(race_opt)
	left.add_child(UI.label("Sex", 14))
	gender_opt = _opt(["Male", "Female"])
	left.add_child(gender_opt)
	# Sex and race pick the race's first portrait of that sex.
	gender_opt.item_selected.connect(func(_i: int): _race_portrait())
	left.add_child(UI.label("Alignment", 14))
	align_opt = _opt(["Good", "Neutral", "Evil"])
	align_opt.select(1)
	left.add_child(align_opt)
	race_opt.item_selected.connect(func(_i):
		_reset_stats()
		_race_portrait())
	# Portrait: browse with the arrows, or click for the overview.
	left.add_child(UI.label("Portrait", 14))
	portrait_idx = MordorPics.default_portrait("m", _c_race())
	portrait_rect = TextureRect.new()
	portrait_rect.custom_minimum_size = Vector2(130, 130)
	portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(portrait_rect)
	# Click the picture (or "All") to see all portraits at once.
	portrait_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait_rect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	portrait_rect.tooltip_text = "Click to see all portraits"
	portrait_rect.gui_input.connect(func(ev: InputEvent):
		var mb := ev as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_portrait_grid())
	var prow2 := UI.hbox(4)
	prow2.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(prow2)
	prow2.add_child(UI.button(" ◀ ", func():
		portrait_idx = MordorPics.step_portrait(portrait_idx, -1)
		_show_portrait()))
	prow2.add_child(UI.button(" All ", _portrait_grid))
	prow2.add_child(UI.button(" ▶ ", func():
		portrait_idx = MordorPics.step_portrait(portrait_idx, 1)
		_show_portrait()))
	_show_portrait()
	align_opt.item_selected.connect(func(_i): _update_create())
	var mid := UI.vbox(4)
	mid.custom_minimum_size.x = 250
	cols.add_child(mid)
	mid.add_child(UI.label("Stats", 14))
	stats_box = UI.vbox(2)
	mid.add_child(stats_box)
	points_lbl = UI.label("", 14)
	mid.add_child(points_lbl)
	var right := UI.vbox(4)
	right.custom_minimum_size.x = 190
	cols.add_child(right)
	right.add_child(UI.label("Guilds Allowed", 14))
	guild_box = UI.vbox(0)
	right.add_child(guild_box)
	var info_row := UI.hbox(4)
	right.add_child(info_row)
	info_row.add_child(UI.expand(UI.button("Guild Info", func(): _guild_info(""))))
	info_row.add_child(UI.expand(UI.button("Race Info", func():
		GuildInfoWindow.open(self, _c_race(), _c_align(), base_stats, "", true))))
	right.add_child(UI.button("Manual", func(): ManualDialog.open(self, "Karakterer" if Lang.lang() == "da" else "Characters")))
	var prow := UI.hbox(6)
	dbox.add_child(prow)
	pw1 = _pw(Lang.t("Adgangskode (valgfri)"))
	pw1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(pw1)
	pw2 = _pw("Re-enter Password")
	pw2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prow.add_child(pw2)
	dbox.add_child(dlg_msg)
	_buttons([["Save Character", _save_character], ["Exit", _close]])
	_reset_stats()
	if UI.pad_ui:
		# Controller: its own screen (PadCreate), which controls the fields in the hidden dialog.
		dialog.visible = false
		pad_create = PadCreate.make(self)
		add_child(pad_create)


func _portrait_grid() -> void:
	PortraitPicker.open(self, portrait_idx, func(n: int):
		portrait_idx = n
		_show_portrait(), _c_race(), "f" if gender_opt.selected == 1 else "m")


func _race_portrait() -> void:
	portrait_idx = MordorPics.default_portrait("f" if gender_opt.selected == 1 else "m", _c_race())
	_show_portrait()


func _show_portrait() -> void:
	if portrait_rect != null:
		portrait_rect.texture = MordorPics.portrait(portrait_idx)


func _opt(items: Array) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for it in items:
		o.add_item(String(it))
	return o


func _update_create() -> void:
	UI.clear(stats_box)
	var lim := Game.race_limits(_c_race())
	var en := {"str": "Strength", "int": "Intelligence", "wis": "Wisdom", "con": "Constitution",
		"cha": "Charisma", "dex": "Dexterity"}
	for k in DB.STATS:
		var row := UI.hbox(4)
		stats_box.add_child(row)
		var l := UI.label(String(en.get(k, k)), 14)
		l.custom_minimum_size.x = 96
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(l)
		var v := UI.field(str(base_stats[k]), 30)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(v)
		for d in [[" - ", -1], [" + ", 1]]:
			var ab := UI.button(d[0], _adjust.bind(k, d[1]))
			ab.add_theme_font_size_override("font_size", 12)
			row.add_child(ab)
		row.add_child(UI.label("(%d-%d)" % [int(lim["min"][k]), int(lim["max"][k])], 13, UI.DIM))
	points_lbl.text = "%d  Stat Points Left" % points_left
	# Guilds Allowed: black = can join now, grey = the stats are too low still.
	UI.clear(guild_box)
	for g in DB.GUILD_ORDER:
		if not Game.guild_allows_race(g, _c_race()):
			continue
		# Wrong alignment: the guild is still listed, with the alignment it needs.
		var need_align := ""
		if not Game.guild_allows_align(g, _c_align()):
			var al := []
			for a in ["good", "neutral", "evil"]:
				if Game.guild_allows_align(g, a):
					al.append(a.capitalize())
			need_align = "/".join(al)
		var ok := need_align == "" and Game.meets_guild(base_stats, g)
		var row := UI.hbox(2)
		guild_box.add_child(row)
		# Click a guild to see its requirements and spells.
		var gb := Button.new()
		gb.text = String(DB.GUILDS[g]["name"]) + (" (%s)" % need_align if need_align != "" else "")
		gb.flat = true
		gb.focus_mode = Control.FOCUS_NONE
		gb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		gb.add_theme_font_size_override("font_size", 14)
		gb.tooltip_text = Lang.t("Vis krav og besværgelser")
		for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
			gb.add_theme_color_override(cn, UI.TEXT if ok else Color(0.5, 0.5, 0.5))
		gb.pressed.connect(_guild_info.bind(String(g)))
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gb)
		# Can the guild be reached with the points the race has? Then the stats can be distributed automatically.
		if need_align != "":
			gb.tooltip_text = Lang.t("Kræver livssyn: %s") % need_align
		elif not ok and not _auto_plan(String(g)).is_empty():
			var ab := UI.button("Auto", _auto_stats.bind(String(g)))
			ab.add_theme_font_size_override("font_size", 11)
			ab.tooltip_text = Lang.t("Fordel evnepoint automatisk, så kravene til %s er opfyldt") % DB.GUILDS[g]["name"]
			row.add_child(ab)
	dlg_msg.text = ""
	dlg_msg.add_theme_color_override("font_color", UI.BAD)
	if not Game.race_allows_align(_c_race(), _c_align()):
		dlg_msg.text = Lang.t("%s kan ikke have det livssyn.") % Lang.t(String(DB.RACES[_c_race()]["name"]))


## Guild Information: requirements and spells for all guilds, with the chosen stats.
func _guild_info(g: String) -> void:
	GuildInfoWindow.open(self, _c_race(), _c_align(), base_stats, g)


func _save_character() -> void:
	if not Game.race_allows_align(_c_race(), _c_align()):
		dlg_msg.text = Lang.t("Racen kan ikke have det livssyn.")
		return
	if pw1.text != pw2.text:
		dlg_msg.text = "Passwords don't match!"
		return
	var c := Game.create_character(name_edit.text.strip_edges(), _c_race(), Game.start_guild(),
		base_stats.duplicate(), _c_align(), "f" if gender_opt.selected == 1 else "m")
	c["portrait"] = portrait_idx
	var err := Game.add_character(c, pw1.text)
	if err != "":
		dlg_msg.text = err
		return
	# As in the original: the new character is loaded, and you press Run.
	Game.loaded = String(c["name"])
	Game.loaded_verified = true
	Game.remember_loaded(Game.loaded)
	Game.goto("title", {})


func _slider(title: String, value: float, cb: Callable) -> Control:
	var row := UI.hbox(8)
	var l := UI.label(title, 14)
	l.custom_minimum_size.x = 170
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.custom_minimum_size.x = 220
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pct := UI.label("%d%%" % roundi(value * 100), 14)
	pct.custom_minimum_size.x = 44
	sl.value_changed.connect(func(v: float):
		pct.text = "%d%%" % roundi(v * 100)
		cb.call(v))
	row.add_child(sl)
	row.add_child(pct)
	return row


func _reset_stats() -> void:
	var lim := Game.race_limits(_c_race())
	base_stats = {}
	for k in DB.STATS:
		base_stats[k] = mini(int(lim["min"][k]) + 5, int(lim["max"][k]))
	points_left = Game.creation_pool(lim, base_stats)
	_update_create()


## Distribution of points so the guild's requirements are met: start from the race's base, raise the
## stats the guild needs, and if necessary take points from stats the guild does not need
## (Charisma first). The rest of the points are yours to distribute. Empty dictionary = impossible.
func _auto_plan(g: String) -> Dictionary:
	var lim := Game.race_limits(_c_race())
	var req: Dictionary = DB.GUILDS[g].get("min", {})
	var st := {}
	for k in DB.STATS:
		st[k] = mini(int(lim["min"][k]) + 5, int(lim["max"][k]))
	var pts := Game.creation_pool(lim, st)
	for k in DB.STATS:
		var need := int(req.get(k, 0))
		if need > int(lim["max"][k]):
			return {}
		if need > int(st[k]):
			pts -= need - int(st[k])
			st[k] = need
	for k in ["cha", "wis", "int", "dex", "con", "str"]:
		if pts >= 0:
			break
		if not DB.STATS.has(k):
			continue
		var floor_v := maxi(int(lim["min"][k]), int(req.get(k, 0)))
		var take := mini(int(st[k]) - floor_v, -pts)
		if take > 0:
			st[k] = int(st[k]) - take
			pts += take
	if pts < 0:
		return {}
	return {"stats": st, "points": pts}


func _auto_stats(g: String) -> void:
	var plan := _auto_plan(g)
	if plan.is_empty():
		return
	base_stats = plan["stats"]
	points_left = int(plan["points"])
	_update_create()
	dlg_msg.add_theme_color_override("font_color", UI.GOOD)
	dlg_msg.text = Lang.t("Evnerne er fordelt til %s. %d point er tilbage at fordele.") % [DB.GUILDS[g]["name"], points_left]


func _adjust(k: String, d: int) -> void:
	var lim := Game.race_limits(_c_race())
	var v := int(base_stats[k]) + d
	if v < int(lim["min"][k]) or v > int(lim["max"][k]):
		return
	if d > 0 and points_left <= 0:
		return
	base_stats[k] = v
	points_left -= d
	_update_create()


func _c_race() -> String:
	return DB.RACE_ORDER[race_opt.selected]


func _c_align() -> String:
	return ["good", "neutral", "evil"][align_opt.selected]


func _update_status() -> void:
	if not is_instance_valid(mordor_status):
		return
	if DB.mordor_loaded:
		mordor_status.text = Lang.t("Bruger Mordors monstre og ting (%s).") % DB.mordor_counts
		mordor_status.add_theme_color_override("font_color", UI.GOOD)
	else:
		mordor_status.text = (Lang.t("Spillet kræver filerne fra din Mordor 1.1. Peg på mappen (fx C:/MORDOR) ")
			+ Lang.t("eller på installeren. Dataene læses kun lokalt."))
		mordor_status.add_theme_color_override("font_color", UI.BAD)
		# Characters made with Mordor data are parked (Game.parked): say so clearly.
		if not Game.parked.is_empty():
			mordor_status.text = Lang.t("Karakterer lavet med Mordor-data er skjult (%d), indtil dataene er indlæst igen. Intet er slettet.") % Game.parked.size() \
				+ "\n" + mordor_status.text
			mordor_status.add_theme_color_override("font_color", UI.BAD)
	_update_play()


## Create/Load/Run/Exchange only work with Mordor 1.1 data loaded.
func _update_play() -> void:
	for b in play_btns:
		if is_instance_valid(b):
			b.disabled = not DB.mordor_loaded or bool(b.get_meta("off", false))


var m2_status: Label
var m2_edit: LineEdit
var m2_btn: Button


func _update_m2(msg: String = "") -> void:
	if not is_instance_valid(m2_status):
		return
	var st := MordorPics.m2_state()
	if msg != "":
		m2_status.text = msg
	elif st == "builtin":
		m2_status.text = "Item icons and portraits from Mordor II are built into this version."
	elif st == "imported":
		m2_status.text = "Using item icons and portraits imported from your Mordor II."
	else:
		m2_status.text = "Point to your Mordor II folder to get its item icons and character portraits. Without them the game still works, just without those pictures."
	m2_status.add_theme_color_override("font_color", UI.GOOD if st != "" else UI.DIM)
	m2_btn.disabled = st == "builtin"
	m2_edit.editable = st != "builtin"


func _browse_m2() -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.title = "Choose your Mordor II folder"
	fd.use_native_dialog = true
	fd.dir_selected.connect(func(dir: String):
		m2_edit.text = dir
		_import_m2())
	add_child(fd)
	UI.popup_dialog(fd, Vector2i(900, 600))


func _import_m2() -> void:
	if m2_edit.text.strip_edges().to_lower().ends_with(".exe"):
		_from_setup("m2", m2_edit.text.strip_edges())
		return
	var r := MordorPics.import_m2(m2_edit.text.strip_edges())
	_update_m2(String(r["msg"]))
	if not r["ok"]:
		m2_status.add_theme_color_override("font_color", UI.BAD)


func _browse() -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.title = Lang.t("Vælg din Mordor-mappe")
	fd.use_native_dialog = true
	fd.dir_selected.connect(func(dir: String):
		path_edit.text = dir
		_import())
	add_child(fd)
	UI.popup_dialog(fd, Vector2i(900, 600))


func _import() -> void:
	if path_edit.text.strip_edges().to_lower().ends_with(".exe"):
		_from_setup("data", path_edit.text.strip_edges())
		return
	var result := MordorImport.import_folder(path_edit.text.strip_edges())
	if not result["ok"]:
		mordor_status.text = String(result["msg"])
		mordor_status.add_theme_color_override("font_color", UI.BAD)
		return
	MordorImport.save_cache(result["data"])
	DB.apply_mordor(MordorImport.load_cache())
	_update_status()
	mordor_status.add_theme_color_override("font_color", UI.GOOD)
	mordor_status.text = String(result["msg"]) + Lang.t(" Henter monsterbilleder…")
	if pic_thread == null or not pic_thread.is_started():
		pic_thread = Thread.new()
		pic_thread.start(_import_pics.bind(path_edit.text.strip_edges(), String(result["msg"])))
	Sound.music("THEME")


func _import_pics(folder: String, msg: String) -> void:
	var n := MordorPics.import_all(folder, 100)
	MordorPics.import_ui(folder)
	call_deferred("_pics_done", n, msg)


func _pics_done(n: int, msg: String) -> void:
	if pic_thread != null:
		pic_thread.wait_to_finish()
		pic_thread = null
	MordorPics.clear()
	if is_inside_tree():
		# Redraw the title screen, so the original's graphics come in right away.
		Game.goto("title", {"msg": msg + Lang.t(" %d monsterbilleder. ") % n})


func _exit_tree() -> void:
	if pic_thread != null and pic_thread.is_started():
		pic_thread.wait_to_finish()
	if setup_thread != null and setup_thread.is_started():
		setup_thread.wait_to_finish()


# --- Directly from an installer (SetupExtract) -----------------------------------------
var setup_thread: Thread


## Pick an installer (exe) for Mordor data ("data") or Mordor II pictures ("m2").
func _browse_setup(kind: String) -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.exe ; Installer"])
	fd.title = "Choose the Mordor II installer" if kind == "m2" else "Choose a Mordor installer"
	fd.use_native_dialog = true
	fd.file_selected.connect(func(path: String): _from_setup(kind, path))
	add_child(fd)
	UI.popup_dialog(fd, Vector2i(900, 600))


## Unpack the installer in a thread (it takes up to half a minute) and then load it like a folder.
func _from_setup(kind: String, path: String) -> void:
	var lbl: Label = m2_status if kind == "m2" else mordor_status
	if setup_thread != null and setup_thread.is_started():
		return
	if not SetupExtract.is_setup(path):
		lbl.text = "This file is not a Mordor installer the game can read."
		lbl.add_theme_color_override("font_color", UI.BAD)
		return
	lbl.text = "Unpacking the installer… This can take up to a minute."
	lbl.add_theme_color_override("font_color", UI.DIM)
	var dest := "user://mordor_setup" if kind == "data" else "user://m2_setup"
	var names: Array = SetupExtract.WANT if kind == "data" else ["MGRAPH32.DLL"]
	setup_thread = Thread.new()
	setup_thread.start(func():
		var r := SetupExtract.extract(path, ProjectSettings.globalize_path(dest), Callable(), names)
		call_deferred("_setup_done", kind, r, ProjectSettings.globalize_path(dest)))


func _setup_done(kind: String, r: Dictionary, dest: String) -> void:
	if setup_thread != null:
		setup_thread.wait_to_finish()
		setup_thread = null
	if not is_inside_tree():
		return
	var lbl: Label = m2_status if kind == "m2" else mordor_status
	if not r["ok"]:
		if is_instance_valid(lbl):
			lbl.text = String(r["msg"])
			lbl.add_theme_color_override("font_color", UI.BAD)
		return
	if kind == "m2":
		m2_edit.text = dest
		_import_m2()
	else:
		path_edit.text = dest
		_import()


func _fmt(n: int) -> String:
	var t := str(n)
	var out := ""
	while t.length() > 3:
		out = "," + t.right(3) + out
		t = t.left(t.length() - 3)
	return t + out


func _same_place(a: Dictionary, b: Dictionary) -> bool:
	var la: Array = a["loc"]
	var lb: Array = b["loc"]
	if int(la[0]) == 0 and int(lb[0]) == 0:
		return true
	return int(la[0]) == int(lb[0]) and int(la[1]) == int(lb[1]) and int(la[2]) == int(lb[2])


func _ex_gold(from: String, to: String, amt: SpinBox) -> void:
	var v := mini(int(amt.value), int(Game.roster[from]["gold"]))
	Game.roster[from]["gold"] = int(Game.roster[from]["gold"]) - v
	Game.roster[to]["gold"] = int(Game.roster[to]["gold"]) + v
	_exchange_view()


func _ex_item(from: String, to: String, k: int) -> void:
	var bag: Array = Game.roster[from]["bag"]
	if k < 0 or k >= bag.size():
		return
	if Game.pack_full(Game.roster[to]):
		ex_note = "\"%s\" has no free slots!" % to
	else:
		ex_note = ""
		Game.move_item(Game.roster[from], "bag", k, Game.roster[to], "bag")
	_exchange_view()


func _set_language(idx: int) -> void:
	Lang.set_language("da" if idx == 1 else "en")
	DB.reload()
	Game.refresh_all_names()
	Game.goto("title")


# --- Update from GitHub (Updater) ------------------------------------------------
static var _auto_checked := false
var updater: Updater
var upd_status: Label
var upd_btn: Button
var upd_notice: Button
var upd_bar: ProgressBar
var upd_msg: Label
var upd_info: Dictionary = {}


func _get_updater() -> Updater:
	if updater == null:
		updater = Updater.new()
		add_child(updater)
		updater.checked.connect(_on_update_checked)
		updater.progress.connect(_on_update_progress)
		updater.finished.connect(_on_update_finished)
	return updater


## Once per run GitHub is asked in the background; if there is a newer version, a button is shown.
func _start_update_check() -> void:
	if bool(Updater.last_info.get("newer", false)):
		_show_update_notice(Updater.last_info)
		return
	if _auto_checked or not Display.check_updates or OS.has_feature("editor"):
		return
	_auto_checked = true
	_get_updater().check()


func _check_now() -> void:
	if is_instance_valid(upd_status):
		upd_status.text = Updater._t("Asking GitHub…", "Spørger GitHub…")
		upd_status.add_theme_color_override("font_color", UI.DIM)
	_get_updater().check()


func _on_update_checked(info: Dictionary) -> void:
	_update_upd_status()
	if pad_opts != null and pad_opts.pad != null:
		pad_opts.pad.refresh()
	if bool(info.get("newer", false)):
		_show_update_notice(info)


func _update_upd_status() -> void:
	if not is_instance_valid(upd_status):
		return
	var info := Updater.last_info
	if info.is_empty():
		upd_status.text = Updater._t("This is version %s.", "Dette er version %s.") % Updater.VERSION
		upd_status.add_theme_color_override("font_color", UI.DIM)
	else:
		upd_status.text = String(info["msg"])
		upd_status.add_theme_color_override("font_color",
			UI.GOOD if bool(info["newer"]) else (UI.DIM if bool(info["ok"]) else UI.BAD))
	if is_instance_valid(upd_btn):
		var newer := bool(info.get("newer", false))
		upd_btn.text = Updater._t("Update…", "Opdatér…") if newer else Updater._t("Check Now", "Tjek nu")
		for c in upd_btn.pressed.get_connections():
			upd_btn.pressed.disconnect(c["callable"])
		upd_btn.pressed.connect(_show_update.bind(info) if newer else _check_now)


## Small button at the bottom right: "Update available: v0.3.0".
func _show_update_notice(info: Dictionary) -> void:
	if is_instance_valid(upd_notice):
		return
	upd_notice = UI.button(Updater._t("Update available: %s", "Ny version: %s") % String(info["tag"]),
		_show_update.bind(info))
	upd_notice.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	upd_notice.offset_left = -280
	upd_notice.offset_top = -60
	upd_notice.offset_right = -8
	upd_notice.offset_bottom = -26
	upd_notice.add_theme_color_override("font_color", UI.GOOD)
	add_child(upd_notice)
	upd_notice.visible = not (UI.pad_ui and overlay.visible)
	if UI.pad_ui:
		_link_notice()


## Controller: down from Exit and About, or right from the right-hand buttons, goes to the update
## button in the corner. Up or left goes back to the menu.
func _link_notice() -> void:
	_glow_button(upd_notice)
	var by_name := {}
	for e in _entries:
		by_name[String(e["text"])] = e["btn"]
	for n in ["Exit", "About..."]:
		Pad.link(by_name[n], SIDE_BOTTOM, upd_notice)
	for n in ["Hall of Records", "Options...", "About..."]:
		Pad.link(by_name[n], SIDE_RIGHT, upd_notice)
	for side in [SIDE_TOP, SIDE_LEFT]:
		Pad.link(upd_notice, side, by_name["About..."])
	for side in [SIDE_BOTTOM, SIDE_RIGHT]:
		Pad.link(upd_notice, side, upd_notice)


func _show_update(info: Dictionary) -> void:
	upd_info = info
	_open_dialog(Updater._t("Update", "Opdatering"), 560)
	var tag := String(info["tag"]).trim_prefix("v")
	dbox.add_child(UI.label(Updater._t("Version %s is ready on GitHub", "Version %s er klar på GitHub") % tag,
		18, UI.GOLD))
	dbox.add_child(UI.wrap_label(Updater._t("You have version %s.", "Du har version %s.") % Updater.VERSION, 14))
	var notes := String(info.get("notes", "")).strip_edges()
	if notes != "":
		var tb := RichTextLabel.new()
		tb.text = notes
		tb.fit_content = false
		tb.scroll_active = true
		tb.custom_minimum_size = Vector2(520, 160)
		tb.selection_enabled = true
		dbox.add_child(tb)
	if Updater.can_self_update():
		var mb := int(info.get("size", 0)) / (1024 * 1024)
		var t := Updater._t("The game downloads the new version (%d MB), replaces %s and starts again. Characters and settings are kept.",
			"Spillet henter den nye version (%d MB), skifter %s ud og starter igen. Karakterer og indstillinger bevares.") % [mb, Updater.exe_path().get_file()]
		if MordorPics.m2_state() == "builtin":
			t += "\n\n" + Updater._t("Note: this build has Mordor II pictures built in. The version on GitHub does not, so import them in Options afterwards.",
				"Bemærk: denne udgave har Mordor II-billeder indbygget. Det har udgaven på GitHub ikke, så importér dem i Options bagefter.")
		dbox.add_child(UI.wrap_label(t, 14))
		upd_bar = ProgressBar.new()
		upd_bar.custom_minimum_size = Vector2(520, 22)
		upd_bar.visible = false
		dbox.add_child(upd_bar)
		upd_msg = UI.wrap_label("", 14, UI.DIM)
		dbox.add_child(upd_msg)
		_buttons([[Updater._t("Update Now", "Opdatér nu"), _do_update], [Updater._t("Web Page", "Webside"), func(): OS.shell_open(String(info["page"]))],
			[Updater._t("Later", "Senere"), _cancel_update]])
	else:
		dbox.add_child(UI.wrap_label(Updater._t("Download the new version from the GitHub page.",
			"Hent den nye version på GitHub-siden."), 14))
		_buttons([[Updater._t("Open Page", "Åbn siden"), func(): OS.shell_open(String(info["page"]))],
			[Updater._t("Later", "Senere"), _close]])
	if UI.pad_ui:
		var row := dbox.get_child(dbox.get_child_count() - 1)
		for b in row.get_children():
			(b as Button).focus_mode = Control.FOCUS_ALL
		Pad.row(row.get_children())
		(row.get_child(0) as Button).call_deferred("grab_focus")


func _do_update() -> void:
	if upd_bar == null or upd_bar.visible:
		return
	upd_bar.visible = true
	upd_bar.value = 0
	upd_msg.text = Updater._t("Downloading…", "Henter…")
	upd_msg.add_theme_color_override("font_color", UI.DIM)
	_get_updater().install(upd_info)


func _cancel_update() -> void:
	if updater != null:
		updater.cancel()
	_close()


func _on_update_progress(done: int, total: int) -> void:
	if not is_instance_valid(upd_bar):
		return
	if total > 0:
		upd_bar.value = 100.0 * done / total
		upd_msg.text = Updater._t("Downloading… %d / %d MB", "Henter… %d / %d MB") % [done / 1048576, total / 1048576]
		if done >= total:
			upd_msg.text = Updater._t("Checking, unpacking and testing the new version…", "Tjekker, pakker ud og tester den nye version…")
	else:
		upd_msg.text = Updater._t("Downloading… %d MB", "Henter… %d MB") % [done / 1048576]


func _on_update_finished(ok: bool, msg: String) -> void:
	if not is_instance_valid(upd_msg):
		return
	upd_msg.text = msg
	upd_msg.add_theme_color_override("font_color", UI.GOOD if ok else UI.BAD)
	if not ok:
		upd_bar.visible = false


# --- Controller (UI.pad_ui): the main menu as a list and Options as tabs ---------------

## Switching between controller and mouse layout (main.gd): the menu is rebuilt, but not in the middle of a dialog,
## so nothing typed is lost.
func can_relayout() -> bool:
	return not overlay.visible


func relayout() -> void:
	Game.goto.call_deferred("title", {"options": pad_opts != null})


## Controller: the main menu keeps its own layout; the selected button gets a gold glow
## that stays within the gap to the neighbouring buttons (6 px).
const GLOW := 5
var _last_btn: Button


func _pad_glow() -> void:
	for e in _entries:
		_glow_button(e["btn"])
	for e in _entries:
		if not (e["btn"] as Button).disabled:
			(e["btn"] as Button).call_deferred("grab_focus")
			break


func _glow_button(b: Button) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var sel_tex := PadHud.tex("menu_button_selected")
	var glow_tex := PadHud.tex("menu_button_glow")
	if sel_tex != null and glow_tex != null:
		_glow_art(b, sel_tex, glow_tex)
	else:
		b.draw.connect(_draw_glow.bind(b))
		b.focus_entered.connect(_glow_changed.bind(b))
		b.focus_exited.connect(_glow_changed.bind(b))
	b.pressed.connect(func(): _last_btn = b)


## The ChatGPT graphics (KortUI): the selected button is drawn with menu_button_selected (scaled down to
## the button's height) and a glow (menu_button_glow, black made transparent) that goes at most GLOW px out.
func _glow_art(b: Button, sel_tex: Texture2D, glow_tex: Texture2D) -> void:
	var k := b.size.y / 128.0
	var sel := NinePatchRect.new()
	sel.texture = sel_tex
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		sel.set_patch_margin(side, 48)
	sel.scale = Vector2(k, k)
	sel.size = b.size / k
	sel.show_behind_parent = true
	sel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sel.visible = false
	b.add_child(sel)
	var kg := float(GLOW) / 32.0
	var glow := NinePatchRect.new()
	glow.texture = glow_tex
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		glow.set_patch_margin(side, 64)
	glow.scale = Vector2(kg, kg)
	glow.position = -Vector2(GLOW, GLOW)
	glow.size = (b.size + Vector2(GLOW, GLOW) * 2.0) / kg
	glow.self_modulate = Color(1, 1, 1, 1)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.visible = false
	b.add_child(glow)
	var empty := StyleBoxEmpty.new()
	var upd := func() -> void:
		var on := b.has_focus()
		sel.visible = on
		glow.visible = on
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			if on:
				b.add_theme_stylebox_override(st, empty)
			else:
				b.remove_theme_stylebox_override(st)
	b.focus_entered.connect(upd)
	b.focus_exited.connect(upd)


func _glow_changed(b: Button) -> void:
	b.self_modulate = Color(1.18, 1.12, 0.95) if b.has_focus() else Color.WHITE
	b.queue_redraw()


func _draw_glow(b: Button) -> void:
	if not b.has_focus():
		return
	# The glow follows the button's cut corners (octagon), so it does not stand as a square.
	var r := Rect2(Vector2.ZERO, b.size)
	for i in range(GLOW, 0, -1):
		var a := 0.75 * (1.0 - float(i - 1) / GLOW)
		b.draw_polyline(_octagon(r.grow(i), 3.0 + i * 0.8), Color(1.0, 0.68, 0.18, a * 0.75), 1.4, true)
	b.draw_polyline(_octagon(r.grow(-2.0), 3.0), Color(1.0, 0.9, 0.45, 0.95), 2.0, true)


static func _octagon(r: Rect2, c: float) -> PackedVector2Array:
	var p := r.position
	var e := r.end
	return PackedVector2Array([Vector2(p.x + c, p.y), Vector2(e.x - c, p.y), Vector2(e.x, p.y + c),
		Vector2(e.x, e.y - c), Vector2(e.x - c, e.y), Vector2(p.x + c, e.y), Vector2(p.x, e.y - c),
		Vector2(p.x, p.y + c), Vector2(p.x + c, p.y)])


## After a dialog: highlight the button that opened it (otherwise the first).
func _refocus() -> void:
	if not UI.pad_ui:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree():
		return
	if is_instance_valid(_last_btn) and _last_btn.is_visible_in_tree():
		_last_btn.call_deferred("grab_focus")
		return
	for e in _entries:
		if not (e["btn"] as Button).disabled:
			(e["btn"] as Button).call_deferred("grab_focus")
			return


func _show_pad_options() -> void:
	if pad_opts != null:
		return
	pad_opts = PadOptions.make({
		"title": true,
		"close": _close_pad_options,
		"lang": _set_language,
		"modern": func(on: bool):
			Display.set_modern(on)
			Game.goto.call_deferred("title", {"options": true}),
		"check_now": _check_now,
		"update": func():
			_close_pad_options()
			_show_update(Updater.last_info),
		"upd_status": func() -> String:
			var info := Updater.last_info
			return Updater._t("This is version %s.", "Dette er version %s.") % Updater.VERSION if info.is_empty() else String(info["msg"]),
		"data_status": func() -> String:
			if DB.mordor_loaded:
				return Lang.t("Bruger Mordors monstre og ting (%s).") % DB.mordor_counts
			return Lang.t("Peg på mappen med din Mordor v1.1 (fx C:/MORDOR), så bruger spillet ") \
				+ Lang.t("originalens monstre og ting. Dataene læses kun lokalt."),
		"classic": func():
			_close_pad_options()
			_show_options(true),
	})
	add_child(pad_opts)


func _close_pad_options() -> void:
	if pad_opts != null:
		pad_opts.queue_free()
		pad_opts = null
	if not overlay.visible:
		_refocus()

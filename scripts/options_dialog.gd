class_name OptionsDialog
extends CenterContainer
## The Options window inside the game (town and dungeon): music, sound effects, display and language.
## The game stands still while the window is open. Mordor data can only be changed from the main menu.

var on_lang: Callable
var allow_lang := true
## Called with the wanted Modern UI (on: bool) instead of switching itself. Otherwise on_lang is used.
var on_ui: Callable


## Open the window on top of `parent`. `on_lang` is called after a language change (for example to redraw the town).
static func open(parent: Control, allow_language: bool = true, lang_cb: Callable = Callable()) -> OptionsDialog:
	var d := OptionsDialog.new()
	d.allow_lang = allow_language
	d.on_lang = lang_cb
	parent.add_child(d)
	return d


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	get_tree().paused = true
	if UI.pad_ui:
		_build_pad()
		return
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var win := UI.window("Game Options")
	add_child(win)
	var body := UI.vbox(10)
	body.custom_minimum_size.x = 720
	UI.window_body(win).add_child(body)
	var cols := UI.hbox(12)
	body.add_child(cols)

	var left := UI.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	var g1 := UI.group("Music Settings")
	g1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(g1)
	var b1 := UI.group_body(g1)
	b1.add_child(_slider("Music Vol.", Sound.music_volume, Sound.set_music_volume))
	b1.add_child(_check("No Music", not Sound.music_on, func(on: bool): Sound.set_music(not on)))
	b1.add_child(_slider("FX Vol.", Sound.sfx_volume, func(v: float):
		Sound.set_sfx_volume(v)
		Sound.play("HIT")))
	b1.add_child(_check("No Sound FX", not Sound.sfx_on, func(on: bool): Sound.set_sfx(not on)))
	b1.add_child(_check("No HELP Sound", not Sound.help_on, func(on: bool): Sound.set_help(not on)))
	b1.add_child(_check("No Message Sound", not Sound.message_on, func(on: bool): Sound.set_message(not on)))

	# Fixes for bugs in the original (all off by default), in their own group below the music.
	var gf := UI.group("Original Bugs")
	left.add_child(gf)
	UI.group_body(gf).add_child(Display.bug_fix_checks(1))
	var side := UI.vbox(8)
	cols.add_child(side)
	var gd := UI.group("Display")
	side.add_child(gd)
	var bd := UI.group_body(gd)
	var res_pick := OptionButton.new()
	res_pick.focus_mode = Control.FOCUS_NONE
	var scr := Display.screen_size()
	for i in Display.SIZES.size():
		var sz: Vector2i = Display.SIZES[i]
		var label := "%d × %d" % [sz.x, sz.y]
		if sz.x == 3840:
			label += " (4K)"
		res_pick.add_item(label)
		if sz.x > scr.x or sz.y > scr.y:
			res_pick.set_item_disabled(i, true)
	res_pick.select(Display.size_index())
	res_pick.custom_minimum_size.x = 170
	res_pick.item_selected.connect(func(i: int): Display.set_size_index(i))
	bd.add_child(res_pick)
	bd.add_child(_check("Fullscreen", Display.fullscreen, func(on: bool): Display.set_fullscreen(on)))
	bd.add_child(_check("Tavern (Mordor II)", Display.tavern, func(on: bool): Display.set_tavern(on)))
	bd.add_child(Display.combat_speed_row())
	bd.add_child(Display.pad_layout_row())
	var bo := _check("Final Boss (Lord of the Deep)", Display.boss, func(on: bool): Display.set_boss(on))
	bo.tooltip_text = "An extra final boss on the deepest level, with a victory screen when he falls.\nThe original has no final boss. Turn off to play it as the original."
	bd.add_child(bo)
	var bs := _check("Busier Store", Display.busy_store, func(on: bool): Display.set_busy_store(on))
	bs.tooltip_text = "Other adventurers trade more with the store each time you return from the dungeon,\nso new items show up more often. The original only restocks a little, mostly after long rests."
	bd.add_child(bs)
	var gs := _check("Equipment Counts for Item Stats", Display.gear_stats, func(on: bool): Display.set_gear_stats(on))
	gs.tooltip_text = "Stats from worn equipment count when an item needs certain stats, such as a tome's Int and Wis 10.\nThe original only uses your natural stats. Turn off to play it as the original."
	bd.add_child(gs)
	var op := _check("Own Pictures (not Mordor II)", Display.own_pics, func(on: bool):
		Display.set_own_pics(on)
		_redraw_lists())
	op.tooltip_text = "Use this mod's own portraits and item icons instead of the Mordor II pictures.\nWithout Mordor II the own pictures are always used. Open windows update when they are redrawn."
	bd.add_child(op)
	# In town the screen is rebuilt right away; in the dungeon it happens when you go up to town.
	var mo := _check("Modern UI", Display.modern, func(on: bool):
		if on_ui.is_valid():
			# The screen decides itself when the switch happens (in combat: afterwards).
			close()
			on_ui.call(on)
			return
		Display.set_modern(on)
		if on_lang.is_valid():
			close()
			on_lang.call())
	mo.tooltip_text = "Parchment windows and wooden buttons, our own town pictures, dungeon textures and monster pictures,\nand the monsters as animated figures in the 3D view. Turn off for the original look.\nThe screen is redrawn at once (in a fight: when the fight is over). Shortcut: F8."
	bd.add_child(mo)
	var ic := _check("Item Icons in Classic", Display.classic_icons, func(on: bool):
		Display.set_classic_icons(on)
		_redraw_lists())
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

	var g0 := UI.group("Language / Sprog")
	left.add_child(g0)
	var b0 := UI.group_body(g0)
	var lang_pick := OptionButton.new()
	lang_pick.focus_mode = Control.FOCUS_NONE
	lang_pick.add_item("English")
	lang_pick.add_item("Dansk")
	lang_pick.select(1 if Lang.lang() == "da" else 0)
	lang_pick.custom_minimum_size.x = 150
	lang_pick.disabled = not allow_lang
	lang_pick.item_selected.connect(_set_language)
	b0.add_child(lang_pick)
	if not allow_lang:
		b0.add_child(UI.wrap_label(Lang.t("Sproget kan skiftes i byen."), 12, UI.DIM))

	var row := UI.hbox(8)
	body.add_child(row)
	# The windows in town and the dungeon can be moved and dragged larger; here they are put back.
	row.add_child(UI.access(UI.button("Reset Windows", func():
		WinLayout.reset_all(get_tree()), 160), "w"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	row.add_child(UI.access(UI.button("OK", close, 110), "o"))


## The controller version: tabs and lists (PadOptions) over the whole screen.
func _build_pad() -> void:
	var po := PadOptions.make({
		"close": close,
		"lang": _set_language if allow_lang else Callable(),
		"modern": func(on: bool):
			if on_ui.is_valid():
				close()
				on_ui.call(on)
				return
			Display.set_modern(on)
			if on_lang.is_valid():
				close()
				on_lang.call(),
		"redraw": _redraw_lists,
		"reset_windows": true,
	})
	po.custom_minimum_size = get_viewport().get_visible_rect().size
	add_child(po)


func close() -> void:
	get_tree().paused = false
	# Form_Unload (FRMOPTIO.BAS:376-387): THEME, if no track is playing.
	if Sound.music_on and not Sound.music_playing():
		Sound.music("THEME")
	queue_free()


func _input(event: InputEvent) -> void:
	var jb := event as InputEventJoypadButton
	if jb != null and jb.pressed and jb.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
		get_viewport().set_input_as_handled()
		close()
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		close()


func _set_language(idx: int) -> void:
	Lang.set_language("da" if idx == 1 else "en")
	DB.reload()
	close()
	if on_lang.is_valid():
		on_lang.call()


func _check(text: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(cb)
	return c


func _slider(title: String, value: float, cb: Callable) -> Control:
	var row := UI.hbox(8)
	var l := UI.label(title, 14)
	l.custom_minimum_size.x = 120
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.custom_minimum_size.x = 180
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.focus_mode = Control.FOCUS_NONE
	var pct := UI.label("%d%%" % roundi(value * 100), 14)
	pct.custom_minimum_size.x = 44
	sl.value_changed.connect(func(v: float):
		pct.text = "%d%%" % roundi(v * 100)
		cb.call(v))
	row.add_child(sl)
	row.add_child(pct)
	return row


## The icon choices show right away: the character window's lists (town and dungeon) are redrawn.
func _redraw_lists() -> void:
	var scr := get_parent()
	if scr == null:
		return
	if scr.has_method("_refresh"):
		scr.call("_refresh")
	elif "sheets" in scr and scr.get("sheets") is Sheets:
		(scr.get("sheets") as Sheets).refresh()

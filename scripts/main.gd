extends Control
## Switches between the screens (title, town, dungeon etc.).

const SCREENS := {
	"title": preload("res://scripts/screens/title.gd"),
	"town": preload("res://scripts/screens/town.gd"),
	"guild": preload("res://scripts/screens/guild.gd"),
	"shop": preload("res://scripts/screens/shop.gd"),
	"temple": preload("res://scripts/screens/temple.gd"),
	"dungeon": preload("res://scripts/screens/dungeon.gd"),
	"gameover": preload("res://scripts/screens/gameover.gd"),
	"victory": preload("res://scripts/screens/victory.gd"),
	"bank": preload("res://scripts/screens/bank.gd"),
	"seer": preload("res://scripts/screens/seer.gd"),
	"confine": preload("res://scripts/screens/confine.gd"),
	"tavern": preload("res://scripts/screens/tavern.gd"),
}

var current: Control


func _ready() -> void:
	# The updater's start test: the old version starts the new one with this flag to see that it
	# can run before it swaps the exes (Updater.selftest).
	if OS.get_cmdline_args().has(Updater.SELFTEST_ARG):
		get_tree().quit(Updater.SELFTEST_CODE)
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Lang.apply_locale()
	# The HD pictures are scaled down nicely with mipmaps.
	Display.load_settings()
	# Clean up after an update from GitHub (the old exe and the downloaded file).
	Updater.cleanup()
	if Display.hd:
		get_tree().root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Display.apply()
	# The game is now called Dejenol Redrawn. (user:// is still called "Mordor", so saved games and
	# loaded data in user:// stay where they are.)
	get_window().title = "Dejenol Redrawn"
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Controller: A = select (ui_accept) and B = back (ui_cancel), which the D-pad already moves between.
	var ja := InputEventJoypadButton.new()
	ja.button_index = JOY_BUTTON_A
	InputMap.action_add_event("ui_accept", ja)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_B
	InputMap.action_add_event("ui_cancel", jb)
	# The pictures and the soundfont lie in a file of their own. If it is missing, download it before
	# anything uses the pictures (the theme does).
	if Media.missing():
		var ms := MediaScreen.new(Media)
		add_child(ms)
		await ms.done
		ms.queue_free()
	Media.cleanup()
	theme = UI.make_theme()
	# Dialog windows (AcceptDialog/ConfirmationDialog) must use the game's theme too.
	get_tree().root.theme = theme
	# The first time (for example on Android) the original's files must be unpacked and the pictures loaded.
	# It takes time, so a message is shown for each step instead of hanging on the splash screen.
	await _import_bundled()
	Game.screen_requested.connect(_on_screen_requested)
	# Controller: new buttons (for example when a list is redrawn) become selectable too.
	get_tree().node_added.connect(func(n: Node):
		if Pad.active and n is Control:
			Pad.enable_focus(n))
	# Sees all input before the screens (last in the tree = first), so the controller layout can switch.
	var watch := PadWatch.new()
	watch.name = "PadWatch"
	get_tree().root.add_child.call_deferred(watch)
	_on_screen_requested("title", {})


## The standalone version: the first time, the original's data and pictures are loaded from the
## bundled folder "mordor", so you do not need the original installed.
var _load_lbl: Label


func _loading(text: String) -> void:
	if _load_lbl == null:
		var cc := CenterContainer.new()
		cc.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(cc)
		_load_lbl = Label.new()
		_load_lbl.add_theme_font_size_override("font_size", 22)
		_load_lbl.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
		_load_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cc.add_child(_load_lbl)
	_load_lbl.text = "Dejenol Redrawn\n\n" + Lang.msg(text)
	# Two frames, so the message actually reaches the screen before the heavy work starts.
	await get_tree().process_frame
	await get_tree().process_frame


func _import_bundled() -> void:
	# The icons for peace, chest etc. were skipped at load before; load them now.
	var src := DB.data_root()
	if DB.mordor_loaded and src != "" and not FileAccess.file_exists("user://mordor_pics/ui_quicksand.png"):
		await _loading("Preparing pictures...")
		MordorPics.import_ui(src)
		MordorPics.clear()
	# Mordor II's icons and portraits: loaded by itself if they are not included and the game is
	# in the usual place.
	if MordorPics.m2_state() == "" and MordorPics.find_m2() != "":
		await _loading("Importing the Mordor II pictures...")
		MordorPics.import_m2(MordorPics.find_m2())
	if DB.mordor_loaded:
		# The loading text is taken down again, also when only "Preparing pictures..." was shown.
		if _load_lbl != null and is_instance_valid(_load_lbl):
			_load_lbl.get_parent().queue_free()
			_load_lbl = null
		return
	var first := not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://mordor/DATA"))
	if first and FileAccess.file_exists("res://mordor.dat"):
		await _loading("First start: unpacking the game files...\n(1 of 4)")
	# Older data (for example after an update) is read again from the same place as before.
	var folder := DB.data_root()
	if folder == "":
		if _load_lbl != null:
			_load_lbl.text = "Dejenol Redrawn\n\n" + Lang.msg("Could not unpack the game files.")
			await get_tree().create_timer(4.0).timeout
			_load_lbl.get_parent().queue_free()
		return
	await _loading(("First start: " if first else "Updating: ") + "reading the game data...\n(2 of 4)")
	var result := MordorImport.import_folder(folder)
	if not result["ok"]:
		_load_lbl.text = "Dejenol Redrawn\n\n" + Lang.msg("Could not read the game data.")
		await get_tree().create_timer(4.0).timeout
		_load_lbl.get_parent().queue_free()
		return
	MordorImport.save_cache(result["data"])
	DB.apply_mordor(MordorImport.load_cache())
	await _loading(("First start: " if first else "Updating: ") + "preparing the monster pictures...\n(3 of 4)  This can take a minute.")
	if not FileAccess.file_exists(MordorPics.path_for(1)):
		MordorPics.import_all(folder, 100)
	await _loading(("First start: " if first else "Updating: ") + "preparing the other pictures...\n(4 of 4)")
	if not FileAccess.file_exists("user://mordor_pics/ui_quicksand.png"):
		MordorPics.import_ui(folder)
	MordorPics.clear()
	_load_lbl.get_parent().queue_free()


## Alt+letter presses the button that has the letter underlined (like the original's "&" keys).
## Controller: see Pad and _pad_input.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad_input(event)
		return
	if Pad.active and (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 4.0 \
			or event is InputEventKey):
		# Back to mouse/keyboard: no yellow highlight.
		Pad.active = false
		var f := get_viewport().gui_get_focus_owner()
		if f != null:
			f.release_focus()
	var k := event as InputEventKey
	# F8: switch between Modern UI and the original's look, in the main menu, in town and in the dungeon.
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F8 and not k.alt_pressed \
			and not k.ctrl_pressed and not k.shift_pressed and current != null \
			and current.has_method("toggle_modern") and not _overlay_open():
		get_viewport().set_input_as_handled()
		current.call("toggle_modern")
		return
	if k == null or not k.pressed or k.echo or not k.alt_pressed or k.ctrl_pressed:
		return
	if k.keycode < KEY_A or k.keycode > KEY_Z:
		return
	if UI.press_access(get_tree(), char(k.keycode).to_lower()):
		get_viewport().set_input_as_handled()


func _pad_input(event: InputEvent) -> void:
	if not Pad.is_pad(event):
		return
	if not Pad.active:
		Pad.active = true
		Pad.enable_focus(current)
	var b := event as InputEventJoypadButton
	if b == null or current == null:
		return
	var screen := String(current.get_script().resource_path.get_file().get_basename())
	if screen == "dungeon":
		return   # the dungeon handles the controller itself
	var handled := true
	match b.button_index:
		JOY_BUTTON_B:
			# Back: the buildings' Exit (Alt+X). In town and on the title screen B does nothing here.
			var popup := screen == "town" and bool(current.call("has_popup"))
			if _overlay_open() or (screen in ["town", "title"] and not popup) or get_viewport().gui_get_focus_owner() is LineEdit:
				handled = false
			else:
				handled = UI.press_access(get_tree(), "x")
		JOY_BUTTON_START:
			if screen in ["town"] and not _overlay_open() and not bool(current.call("has_popup")):
				current.call("open_options")
			else:
				handled = false
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			if Game.party.size() > 1 and screen != "title":
				var step := -1 if b.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
				Game.active = posmod(Game.active + step, Game.party.size())
				if current.has_method("_refresh"):
					current.call("_refresh")
				var pop = current.get("_popup")
				if pop != null and is_instance_valid(pop) and pop.has_method("_refresh"):
					pop.call("_refresh")
				elif current.get("sheets") != null:
					current.get("sheets").call("refresh")
			else:
				handled = false
		_:
			handled = false
	if handled:
		get_viewport().set_input_as_handled()


## A window on top of the screen (Options, Guild Info etc.)?
func _overlay_open() -> bool:
	for ch in current.get_children():
		if ch is CenterContainer and (ch is OptionsDialog or ch is GuildInfoWindow):
			return true
		if ch is Window and (ch as Window).visible:
			return true
	# Also inside an open building (for example the guild's confirmations and the Library).
	for ch in current.find_children("*", "", true, false):
		if ch is Window and (ch as Window).visible:
			return true
		if (ch is OptionsDialog or ch is GuildInfoWindow or ch is LibraryDialog or ch is ManualDialog) \
				and (ch as Control).is_visible_in_tree():
			return true
	return false


## Small node placed last under the root, so it sees all input first.
class PadWatch extends Node:
	func _input(event: InputEvent) -> void:
		Pad.note_input(event)
		# Controller: A on a text field opens the on-screen keyboard.
		var jb := event as InputEventJoypadButton
		if jb == null or not jb.pressed or jb.button_index != JOY_BUTTON_A:
			return
		var le := get_viewport().gui_get_focus_owner() as LineEdit
		for w in get_viewport().get_embedded_subwindows():
			if w.visible and w.gui_get_focus_owner() is LineEdit:
				le = w.gui_get_focus_owner() as LineEdit
		if le == null or not le.editable or not le.is_visible_in_tree() or PadKeyboard.is_open(get_tree()):
			return
		get_viewport().set_input_as_handled()
		PadKeyboard.for_line_edit(le)


var _relayout_wait := 0.0


## Controller layout: the screen is rebuilt when the player switches between controller and mouse/keyboard.
## Only when no window or dialog is open, and at most once a second.
func _check_layout(delta: float) -> void:
	_relayout_wait = maxf(0.0, _relayout_wait - delta)
	if current == null or _relayout_wait > 0.0 or Display.use_pad_ui() == UI.pad_ui:
		return
	if not current.has_method("relayout") or _overlay_open():
		return
	if current.has_method("can_relayout") and not bool(current.call("can_relayout")):
		return
	_relayout_wait = 1.0
	UI.pad_ui = Display.use_pad_ui()
	current.call("relayout")


func _process(delta: float) -> void:
	_check_layout(delta)
	# With a controller something must always be highlighted (except in the dungeon, where the D-pad walks).
	if not Pad.active or current == null:
		return
	if current.has_method("pad_owns_input") and bool(current.call("pad_owns_input")):
		return
	for ch in current.get_children():
		if ch is Window and (ch as Window).visible:
			return
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree():
		return
	var target: Control = null
	for ch in current.get_children():
		if ch is CenterContainer and ch.is_visible_in_tree():
			target = Pad.first_focusable(ch)
	if target == null and current.has_method("pad_first"):
		target = current.call("pad_first")
	if target == null:
		target = Pad.first_focusable(current)
	if target != null:
		target.grab_focus()


## The buildings open as movable windows on top of the town instead of a screen of their own.
const POPUPS := ["shop", "guild", "temple", "bank", "seer", "confine", "tavern"]


func _on_screen_requested(screen: String, args: Dictionary) -> void:
	var town_now := current != null and String(current.get_script().resource_path.get_file()) == "town.gd"
	if town_now and screen in POPUPS:
		var p: Control = SCREENS[screen].new()
		p.set_meta("popup", screen)
		if p.has_method("setup"):
			p.call("setup", args)
		current.call("open_popup", p)
		return
	if town_now and screen == "town" and bool(current.call("has_popup")) and not args.has("from_dungeon") \
			and not args.has("redraw"):
		current.call("close_popup", String(args.get("msg", "")))
		return
	var prev := String(current.get_script().resource_path.get_file().get_basename()) if current else ""
	if current:
		remove_child(current)
		current.queue_free()
	# Controller layout or the normal one: the screen is built according to UI.pad_ui.
	UI.pad_ui = Display.use_pad_ui()
	var s: Control = SCREENS[screen].new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	if s.has_method("setup"):
		s.call("setup", args)
	current = s
	add_child(s)
	# Like the original's Form_Load: the menu THEME (FRMMENU.BAS:132), the town CITY (FRMCTYM.BAS:87),
	# the dungeon DUNGEON (FRMDUNM.BAS:239). A track is played once; after that Sound chooses by itself
	# every 10th second (sub1A50). Victory and game over do not exist in the original and do not change it.
	match screen:
		"title":
			Sound.music("THEME")
		"dungeon":
			# Only when you go down into the dungeon, not on stairs, F8 or after combat.
			if prev != "dungeon":
				Sound.music("DUNGEON")
		"town":
			# Not when the town is just redrawn (F8, Options).
			if prev != "town":
				Sound.music("CITY")

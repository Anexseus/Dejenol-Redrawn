extends Control
## Skifter mellem skærmene (titel, by, dungeon osv.).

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
	# Opdateringens starttest: den gamle udgave starter den nye med dette flag for at se, at den
	# kan køre, før den bytter exe'erne (Updater.selftest).
	if OS.get_cmdline_args().has(Updater.SELFTEST_ARG):
		get_tree().quit(Updater.SELFTEST_CODE)
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Lang.apply_locale()
	# HD-billederne skaleres pænt ned med mipmaps.
	Display.load_settings()
	# Ryd op efter en opdatering fra GitHub (den gamle exe og den hentede fil).
	Updater.cleanup()
	if Display.hd:
		get_tree().root.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	Display.apply()
	# Spillet hedder nu Dejenol Redrawn. (user:// hedder stadig "Mordor", så gemte spil og
	# indlæste data i user:// bliver liggende, hvor de er.)
	get_window().title = "Dejenol Redrawn"
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Controller: A = vælg (ui_accept) og B = tilbage (ui_cancel), som D-pad allerede flytter.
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
	# Også dialogvinduer (AcceptDialog/ConfirmationDialog) skal bruge spillets tema.
	get_tree().root.theme = theme
	# Første gang (fx på Android) skal originalens filer pakkes ud og billederne hentes ind.
	# Det tager tid, så der vises en besked med hvert trin, i stedet for at hænge på startbilledet.
	await _import_bundled()
	Game.screen_requested.connect(_on_screen_requested)
	# Controller: nye knapper (fx når en liste tegnes forfra) bliver også valgbare.
	get_tree().node_added.connect(func(n: Node):
		if Pad.active and n is Control:
			Pad.enable_focus(n))
	# Ser al input før skærmene (sidst i træet = først), så controller-layoutet kan skifte.
	var watch := PadWatch.new()
	watch.name = "PadWatch"
	get_tree().root.add_child.call_deferred(watch)
	_on_screen_requested("title", {})


## Den selvstændige udgave: første gang indlæses originalens data og billeder fra den
## medfølgende mappe "mordor", så man ikke skal have originalen installeret.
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
	# To billeder, så beskeden faktisk når skærmen, før det tunge arbejde går i gang.
	await get_tree().process_frame
	await get_tree().process_frame


func _import_bundled() -> void:
	# Ikonerne for fred, kiste osv. blev tidligere sprunget over ved indlæsningen – hent dem nu.
	var src := DB.data_root()
	if DB.mordor_loaded and src != "" and not FileAccess.file_exists("user://mordor_pics/ui_quicksand.png"):
		await _loading("Preparing pictures...")
		MordorPics.import_ui(src)
		MordorPics.clear()
	# Mordor II's ikoner og portrætter: hentes selv, hvis de ikke følger med, og spillet ligger
	# det sædvanlige sted.
	if MordorPics.m2_state() == "" and MordorPics.find_m2() != "":
		await _loading("Importing the Mordor II pictures...")
		MordorPics.import_m2(MordorPics.find_m2())
		if DB.mordor_loaded:
			_load_lbl.get_parent().queue_free()
			_load_lbl = null
	if DB.mordor_loaded:
		return
	var first := not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://mordor/DATA"))
	if first and FileAccess.file_exists("res://mordor.dat"):
		await _loading("First start: unpacking the game files...\n(1 of 4)")
	# Ældre data (fx efter en opdatering) læses igen fra samme sted som før.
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


## Alt+bogstav trykker den knap, der har bogstavet understreget (som originalens "&"-taster).
## Controller: se Pad og _pad_input.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_pad_input(event)
		return
	if Pad.active and (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 4.0 \
			or event is InputEventKey):
		# Tilbage til mus/tastatur: ingen gul markering.
		Pad.active = false
		var f := get_viewport().gui_get_focus_owner()
		if f != null:
			f.release_focus()
	var k := event as InputEventKey
	# F8: skift mellem Modern UI og originalens udseende, i hovedmenuen, i byen og i dybet.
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
		return   # dybet styrer selv controlleren
	var handled := true
	match b.button_index:
		JOY_BUTTON_B:
			# Tilbage: bygningernes Exit (Alt+X). I byen og på titelskærmen gør B ingenting her.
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


## Et vindue oven på skærmen (Options, Guild Info osv.)?
func _overlay_open() -> bool:
	for ch in current.get_children():
		if ch is CenterContainer and (ch is OptionsDialog or ch is GuildInfoWindow):
			return true
		if ch is Window and (ch as Window).visible:
			return true
	# Også inde i en åben bygning (fx gildets bekræftelser og Library).
	for ch in current.find_children("*", "", true, false):
		if ch is Window and (ch as Window).visible:
			return true
		if (ch is OptionsDialog or ch is GuildInfoWindow or ch is LibraryDialog or ch is ManualDialog) \
				and (ch as Control).is_visible_in_tree():
			return true
	return false


## Lille knude, der lægges sidst under roden, så den ser al input først.
class PadWatch extends Node:
	func _input(event: InputEvent) -> void:
		Pad.note_input(event)
		# Controller: A på et tekstfelt åbner skærmtastaturet.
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


## Controller-layout: skærmen bygges om, når spilleren skifter mellem controller og mus/tastatur.
## Kun når intet vindue eller dialog er åbent, og højst én gang i sekundet.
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
	# Med controller skal noget altid være markeret (undtagen i dybet, hvor D-pad går).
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


## Bygningerne åbnes som flytbare vinduer oven på byen i stedet for en skærm for sig.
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
	# Controller-layout eller det normale: skærmen bygges efter UI.pad_ui.
	UI.pad_ui = Display.use_pad_ui()
	var s: Control = SCREENS[screen].new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	if s.has_method("setup"):
		s.call("setup", args)
	current = s
	add_child(s)
	# Som originalens Form_Load: menuen THEME (FRMMENU.BAS:132), byen CITY (FRMCTYM.BAS:87),
	# dybet DUNGEON (FRMDUNM.BAS:239). Et nummer spilles én gang; bagefter vælger Sound selv
	# hvert 10. sekund (sub1A50). Sejr og game over findes ikke i originalen og skifter ikke.
	match screen:
		"title":
			Sound.music("THEME")
		"dungeon":
			# Kun når man kommer ned i dybet, ikke ved trapper, F8 eller efter kamp.
			if prev != "dungeon":
				Sound.music("DUNGEON")
		"town":
			# Ikke når byen blot tegnes om (F8, Options).
			if prev != "town":
				Sound.music("CITY")

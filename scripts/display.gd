class_name Display
extends RefCounted
## Display settings: resolution and fullscreen. Saved in user://display.json.
## The UI is scaled (stretch "canvas_items"), so everything is drawn sharp at the chosen resolution.

const PATH := "user://display.json"
const SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160)]

static var size := Vector2i(1600, 900)
static var fullscreen := false
## Upscaled pictures (res://hd, made with Real-ESRGAN) instead of the original's small ones.
static var hd := true
## The tavern with news and bounties from Mordor II (an addition to the first game).
static var tavern := true
## Fix the original's bug: the monsters' defense counts when you hit them (0 in the original).
static var fix_mdef := false
## Fix the original's reversed poison gas and spore trap (high resistance protects). On = fixed. Off by default, like the original.
static var fix_traps := false
## More fixes of the original's bugs. All are off by default, so the game behaves like the original.
## A monster's spell is added to the strikes before it (the original: replaces them, MONSMOD.BAS:2839).
static var fix_mon_spell := false
## A thief can also take the item in the pack's first slot (the original: never, MONSMOD.BAS:3351).
static var fix_theft := false
## A companion's spell is checked against the monster's immunity to magic (the original: the companion's
## own, MONSMOD.BAS:2556).
static var fix_comp_spell := false
## A companion's stoning is checked against the monster's Constitution (the original: the companion's own).
static var fix_comp_stone := false
## The monster class for a room is chosen by each class's own weight (the original: the first class
## counts double, and the rest are weighed with the class before, MONSMOD.BAS:1542-1552).
static var fix_class_odds := false
## A forfeited quest takes back the hits a level gives (the original: two too few of the
## random part, FRMCTYG.BAS:862-885).
static var fix_forfeit := false
## The group "Original Bugs" in Options: [setting, name, explanation]. Both Options windows
## builds the group from here (bug_fix_checks), so they always show the same settings.
const BUG_FIXES := [
	["fix_mdef", "Fix: Monster Defense",
		"The original ignores a monster's defense when you hit it (it is always 0).\nTurn on to let it count: harder fights, as the game was meant to be."],
	["fix_traps", "Fix: Chest Trap Resistance",
		"The original's poison gas and disease spore traps work backwards: with no resistance you are never hit,\nand high resistance makes it more likely. Turn on to let resistance protect you, as in combat."],
	["fix_mon_spell", "Fix: Monster Spell Damage",
		"When several monsters attack you and one of them casts a spell, the original throws away\nthe damage of the blows that came before the spell. Turn on to count both the blows and the spell."],
	["fix_theft", "Fix: Thief's Reach",
		"In the original a thieving monster can never take the item in the first slot of your pack.\nTurn on to let it reach every slot."],
	["fix_comp_spell", "Fix: Companion Spells",
		"In the original a companion's spell tests the companion's own immunity to magic instead of the monster's:\nan immune companion's spells do nothing, and an immune monster takes them in full. Turn on to test the monster."],
	["fix_comp_stone", "Fix: Companion Stoning",
		"When a companion tries to turn a monster to stone, the original tests the companion's own Constitution\ninstead of the monster's. Turn on to test the monster's."],
	["fix_class_odds", "Fix: Monster Class Odds",
		"When the original picks the kind of monster for a room, the first kind on its list counts twice,\nand every later kind gets the odds of the kind before it. Turn on to give each kind its own odds."],
	["fix_forfeit", "Fix: Forfeit Quest Hit Points",
		"Giving up a quest takes back the hit points of the lost levels. The original takes back two too few\nof the random part (it can even give one back). Turn on to take back what a level-up gives."],
]
## Lord of the Deep: an extra final boss on the bottom level (an addition; the original has none).
static var boss := true
## Livelier store: other adventurers trade more with the store every time the party comes home
## from the dungeon (an addition; in the original only a little new comes in, mostly after a long rest).
static var busy_store := false
## Equipment bonuses count when an item needs certain stats (for example tomes: Int and Wis 10).
## A deviation; the original's fn11B6 only uses the natural stats. Off by default.
static var gear_stats := false
## Icons next to items in the lists in the classic look (the original has none; modern always has them).
static var classic_icons := false
## Our own portraits and icons (own_art) instead of Mordor II's. Without Mordor II they are always used.
static var own_pics := false
## Monsters as figures in the 3D corridor during combat (own_art/monsters), when pictures exist.
static var monsters3d := true
## Our own monster figures as still pictures instead of the original's illustrations.
static var own_monster_pics := true
## Chests as 3D boxes on the floor in the dungeon (otherwise only in the chest window).
static var chests3d := false
## Glowing slashes over the monster figure in 3D when it is hit (our own).
static var slash_fx := true
## Big touch buttons (arrows, Fight etc.) in a window of their own in the dungeon, for phone/tablet.
## Fantasy UI (own_art/ui): parchment, wood and our own building pictures. Off = the original's grey.
static var fantasy_ui := true
## Our own dungeon textures (own_art/dungeon): walls, floors, ceilings and doors with a theme by depth.
static var own_dungeon := true
## Modern look: one setting for the fantasy UI, our own dungeon textures, our own
## monster pictures and monsters in 3D. Off = the original's look.
static var modern := true
static var touch_pad := OS.has_feature("mobile")
## Ask GitHub for a new version when the main menu is shown (once per run).
static var check_updates := true
## Combat speed: 1 = the original's pace (one round per second), 2 = twice as fast etc.
static var combat_speed := 1.0
const COMBAT_SPEEDS := [[1.0, "Normal (original)", "Normal (originalen)"], [1.5, "Fast", "Hurtig"],
	[2.0, "Faster", "Hurtigere"], [3.0, "Fastest", "Hurtigst"]]
## Controller layout: "auto" (switch when the controller or the mouse is used), "always" or "never".
static var pad_layout := "auto"
const PAD_LAYOUTS := [["auto", "Auto", "Auto"], ["always", "Always", "Altid"], ["never", "Never", "Aldrig"]]
## The immersive dungeon with mouse and keyboard (Modern UI only): the 3D picture over the whole screen and the party
## as cards at the bottom, as in the controller layout. Character sheet, bag and map are opened with keys.
static var immersive := false
## The button guide in the dungeon (controller layout): "auto" = fades out when you walk and back in when
## you stand still; "always" = always shown; "off" = turned off.
static var pad_guide := "auto"
const PAD_GUIDES := [["auto", "Hide While Walking", "Skjul når man går"], ["always", "Always", "Altid"], ["off", "Off", "Fra"]]
## Controller layout: squares across the minimap in the dungeon (0 = the whole level). Right stick left/right.
static var minimap_view := 0
const MINIMAP_VIEWS := [0, 20, 15, 11, 7]
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		# First time: the largest 16:9 size that fits the screen.
		size = best_fit()
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(d) == TYPE_DICTIONARY:
		size = Vector2i(int(d.get("w", 1600)), int(d.get("h", 900)))
		fullscreen = bool(d.get("fullscreen", false))
		hd = bool(d.get("hd", true))
		tavern = bool(d.get("tavern", true))
		fix_mdef = bool(d.get("fix_mdef", false))
		fix_traps = bool(d.get("fix_traps", false))
		fix_mon_spell = bool(d.get("fix_mon_spell", false))
		fix_theft = bool(d.get("fix_theft", false))
		fix_comp_spell = bool(d.get("fix_comp_spell", false))
		fix_comp_stone = bool(d.get("fix_comp_stone", false))
		fix_class_odds = bool(d.get("fix_class_odds", false))
		fix_forfeit = bool(d.get("fix_forfeit", false))
		boss = bool(d.get("boss", true))
		gear_stats = bool(d.get("gear_stats", false))
		busy_store = bool(d.get("busy_store", false))
		classic_icons = bool(d.get("classic_icons", false))
		own_pics = bool(d.get("own_pics", false))
		monsters3d = bool(d.get("monsters3d", true))
		own_monster_pics = bool(d.get("own_monster_pics", true))
		chests3d = bool(d.get("chests3d", false))
		slash_fx = bool(d.get("slash_fx", true))
		fantasy_ui = bool(d.get("fantasy_ui", true))
		own_dungeon = bool(d.get("own_dungeon", true))
		modern = bool(d.get("modern", fantasy_ui))
		fantasy_ui = modern
		own_dungeon = modern
		own_monster_pics = modern
		monsters3d = modern
		# HD is no longer a setting: our own pictures and nice filtering always; the
		# upscaled original pictures (res://hd) are only used if they exist.
		hd = true
		touch_pad = bool(d.get("touch_pad", OS.has_feature("mobile")))
		check_updates = bool(d.get("check_updates", true))
		combat_speed = clampf(float(d.get("combat_speed", 1.0)), 1.0, 3.0)
		immersive = bool(d.get("immersive", false))
		pad_layout = String(d.get("pad_layout", "auto"))
		if not pad_layout in ["auto", "always", "never"]:
			pad_layout = "auto"
		pad_guide = String(d.get("pad_guide", "auto"))
		if not pad_guide in ["auto", "always", "off"]:
			pad_guide = "auto"
		minimap_view = int(d.get("minimap_view", 0))
		if not minimap_view in MINIMAP_VIEWS:
			minimap_view = 0


static func save_settings() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"w": size.x, "h": size.y, "fullscreen": fullscreen, "hd": hd, "tavern": tavern, "fix_mdef": fix_mdef, "fix_traps": fix_traps, "fix_mon_spell": fix_mon_spell, "fix_theft": fix_theft, "fix_comp_spell": fix_comp_spell, "fix_comp_stone": fix_comp_stone, "fix_class_odds": fix_class_odds, "fix_forfeit": fix_forfeit, "boss": boss, "gear_stats": gear_stats, "busy_store": busy_store, "classic_icons": classic_icons, "own_pics": own_pics, "monsters3d": monsters3d, "own_monster_pics": own_monster_pics, "chests3d": chests3d, "slash_fx": slash_fx, "touch_pad": touch_pad, "fantasy_ui": fantasy_ui, "own_dungeon": own_dungeon, "modern": modern, "check_updates": check_updates, "combat_speed": combat_speed, "pad_layout": pad_layout, "pad_guide": pad_guide, "immersive": immersive, "minimap_view": minimap_view}))
		f.close()


## The screen's full resolution (for example 2560×1440). Resolutions up to that can be chosen.
static func screen_size() -> Vector2i:
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


static func best_fit() -> Vector2i:
	var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen()).size
	var best: Vector2i = SIZES[0]
	for s in SIZES:
		if s.x <= scr.x and s.y <= scr.y - 40:
			best = s
	return best


static func apply() -> void:
	load_settings()
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var scr_rect := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	# The screen's own resolution (for example 1440p on a 1440p screen) is larger than the space without
	# the taskbar: then the window is maximized and fills the whole screen.
	if size.x > scr_rect.size.x or size.y > scr_rect.size.y:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var s := Vector2i(mini(size.x, scr_rect.size.x), mini(size.y, scr_rect.size.y))
	DisplayServer.window_set_size(s)
	DisplayServer.window_set_position(scr_rect.position + (scr_rect.size - s) / 2)


static func set_size_index(i: int) -> void:
	size = SIZES[clampi(i, 0, SIZES.size() - 1)]
	save_settings()
	apply()


static func set_hd(on: bool) -> void:
	hd = on
	save_settings()
	MordorPics.clear()


static func set_immersive(on: bool) -> void:
	immersive = on
	save_settings()


## Checkbox for Options: Immersive Dungeon (only with Modern UI).
static func immersive_check() -> CheckBox:
	var cb := CheckBox.new()
	cb.text = "Immersive Dungeon"
	cb.button_pressed = immersive
	cb.focus_mode = Control.FOCUS_NONE
	cb.tooltip_text = "Modern UI with mouse and keyboard: the 3D view fills the screen and the party stands as cards\nat the bottom, like the controller layout. C = character, B = bag, X = Cast / Use, M = big map.\nShortcut in the dungeon: V."
	cb.toggled.connect(func(on: bool): set_immersive(on))
	return cb


static func set_touch_pad(on: bool) -> void:
	touch_pad = on
	save_settings()


static func set_fix_mdef(on: bool) -> void:
	fix_mdef = on
	save_settings()


static func set_fix_traps(on: bool) -> void:
	fix_traps = on
	save_settings()


static func bug_fix(key: String) -> bool:
	match key:
		"fix_mdef":
			return fix_mdef
		"fix_traps":
			return fix_traps
		"fix_mon_spell":
			return fix_mon_spell
		"fix_theft":
			return fix_theft
		"fix_comp_spell":
			return fix_comp_spell
		"fix_comp_stone":
			return fix_comp_stone
		"fix_class_odds":
			return fix_class_odds
		"fix_forfeit":
			return fix_forfeit
	return false


static func set_bug_fix(key: String, on: bool) -> void:
	match key:
		"fix_mdef":
			fix_mdef = on
		"fix_traps":
			fix_traps = on
		"fix_mon_spell":
			fix_mon_spell = on
		"fix_theft":
			fix_theft = on
		"fix_comp_spell":
			fix_comp_spell = on
		"fix_comp_stone":
			fix_comp_stone = on
		"fix_class_odds":
			fix_class_odds = on
		"fix_forfeit":
			fix_forfeit = on
	save_settings()


## The checkboxes for the group "Original Bugs", in `columns` columns (so the group does not
## get taller than the screen).
static func bug_fix_checks(columns: int = 1) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = maxi(1, columns)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	for f in BUG_FIXES:
		var key := String(f[0])
		var c := CheckBox.new()
		c.text = String(f[1])
		c.tooltip_text = String(f[2])
		c.button_pressed = bug_fix(key)
		c.focus_mode = Control.FOCUS_NONE
		c.toggled.connect(func(on: bool): set_bug_fix(key, on))
		grid.add_child(c)
	return grid


static func set_slash_fx(on: bool) -> void:
	slash_fx = on
	save_settings()


static func set_chests3d(on: bool) -> void:
	chests3d = on
	save_settings()


static func set_own_monster_pics(on: bool) -> void:
	own_monster_pics = on
	save_settings()


static func set_modern(on: bool) -> void:
	modern = on
	own_dungeon = on
	own_monster_pics = on
	monsters3d = on
	set_fantasy_ui(on)


static func set_own_dungeon(on: bool) -> void:
	own_dungeon = on
	save_settings()


static func set_monsters3d(on: bool) -> void:
	monsters3d = on
	save_settings()


static func set_own_pics(on: bool) -> void:
	own_pics = on
	save_settings()
	MordorPics.clear_pic_cache()


static func set_fantasy_ui(on: bool) -> void:
	fantasy_ui = on
	save_settings()
	MordorPics.clear_ui_cache()
	# New theme right away; windows that are already built get the full look at the next screen change.
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		var th := UI.make_theme()
		tree.root.theme = th
		for c in tree.root.get_children():
			if c is Control:
				c.theme = th


static func set_classic_icons(on: bool) -> void:
	classic_icons = on
	save_settings()


## Should the item lists show icons? Always in modern, only by choice in classic.
static func item_icons() -> bool:
	return modern or classic_icons


## Zoom the minimap one step in (1) or out (-1). false = already at the end.
static func step_minimap(delta: int) -> bool:
	var i := clampi(MINIMAP_VIEWS.find(minimap_view) + delta, 0, MINIMAP_VIEWS.size() - 1)
	if MINIMAP_VIEWS[i] == minimap_view:
		return false
	minimap_view = MINIMAP_VIEWS[i]
	save_settings()
	return true


static func set_combat_speed(v: float) -> void:
	combat_speed = clampf(v, 1.0, 3.0)
	save_settings()


## Seconds per combat round at the chosen speed.
static func combat_round_time(base: float) -> float:
	return base / maxf(1.0, combat_speed)


## The selector for Options (both Game Options and the main menu's Options).
## The Game tab in the Options windows (mouse and keyboard): combat speed and the choices that change the rules.
static func gameplay_options(box: Control) -> void:
	box.add_child(combat_speed_row())
	var rows := [
		["Tavern (Mordor II)", tavern, set_tavern, ""],
		["Final Boss (Lord of the Deep)", boss, set_boss,
			"An extra final boss on the deepest level, with a victory screen when he falls.\nThe original has no final boss. Turn off to play it as the original."],
		["Busier Store", busy_store, set_busy_store,
			"Other adventurers trade more with the store each time you return from the dungeon,\nso new items show up more often. The original only restocks a little, mostly after long rests."],
		["Equipment Counts for Item Stats", gear_stats, set_gear_stats,
			"Stats from worn equipment count when an item needs certain stats, such as a tome's Int and Wis 10.\nThe original only uses your natural stats. Turn off to play it as the original."],
	]
	for r in rows:
		var c := CheckBox.new()
		c.text = String(r[0])
		c.button_pressed = bool(r[1])
		c.tooltip_text = String(r[3])
		c.focus_mode = Control.FOCUS_NONE
		c.toggled.connect(r[2])
		box.add_child(c)


static func combat_speed_row() -> Control:
	var row := UI.hbox(6)
	var da := Lang.lang() == "da"
	row.add_child(UI.label("Kampfart" if da else "Combat Speed", 14))
	var pick := OptionButton.new()
	for i in COMBAT_SPEEDS.size():
		pick.add_item(String(COMBAT_SPEEDS[i][2 if da else 1]))
		if is_equal_approx(float(COMBAT_SPEEDS[i][0]), combat_speed):
			pick.select(i)
	pick.tooltip_text = ("Hvor hurtigt kamprunderne kommer. Originalen har én runde i sekundet." if da
		else "How fast the combat rounds come. The original has one round per second.")
	pick.item_selected.connect(func(i: int): set_combat_speed(float(COMBAT_SPEEDS[i][0])))
	row.add_child(pick)
	return row


## Should the screens be built with the controller layout now?
static func use_pad_ui() -> bool:
	match pad_layout:
		"always":
			return true
		"never":
			return false
	return Pad.layout_pad


static func set_pad_layout(v: String) -> void:
	pad_layout = v
	save_settings()


static func pad_layout_row() -> Control:
	var row := UI.hbox(6)
	var da := Lang.lang() == "da"
	row.add_child(UI.label("Controller-layout" if da else "Controller Layout", 14))
	var pick := OptionButton.new()
	for i in PAD_LAYOUTS.size():
		pick.add_item(String(PAD_LAYOUTS[i][2 if da else 1]))
		if String(PAD_LAYOUTS[i][0]) == pad_layout:
			pick.select(i)
	pick.tooltip_text = ("Auto: skærmen skifter til controller-layoutet, når du trykker på controlleren,\nog tilbage, når du bruger musen eller tastaturet." if da
		else "Auto: the screen switches to the controller layout when you press the controller,\nand back when you use the mouse or keyboard.")
	pick.item_selected.connect(func(i: int): set_pad_layout(String(PAD_LAYOUTS[i][0])))
	row.add_child(pick)
	return row


static func set_pad_guide(v: String) -> void:
	pad_guide = v
	save_settings()


const PAD_GUIDE_TIP_DA := "Knapguiden til højre i dybet med controller.\nSkjul når man går: den toner ud, når I går eller drejer, og frem igen, når I står stille."
const PAD_GUIDE_TIP := "The button guide on the right in the dungeon with a controller.\nHide While Walking: it fades out while you walk or turn, and back when you stand still."


static func pad_guide_row() -> Control:
	var row := UI.hbox(6)
	var da := Lang.lang() == "da"
	row.add_child(UI.label("Knapguide" if da else "Button Guide", 14))
	var pick := OptionButton.new()
	for i in PAD_GUIDES.size():
		pick.add_item(String(PAD_GUIDES[i][2 if da else 1]))
		if String(PAD_GUIDES[i][0]) == pad_guide:
			pick.select(i)
	pick.tooltip_text = PAD_GUIDE_TIP_DA if da else PAD_GUIDE_TIP
	pick.item_selected.connect(func(i: int): set_pad_guide(String(PAD_GUIDES[i][0])))
	row.add_child(pick)
	return row


static func set_check_updates(on: bool) -> void:
	check_updates = on
	save_settings()


static func set_busy_store(on: bool) -> void:
	busy_store = on
	save_settings()


static func set_gear_stats(on: bool) -> void:
	gear_stats = on
	save_settings()


static func set_boss(on: bool) -> void:
	boss = on
	save_settings()


static func set_tavern(on: bool) -> void:
	tavern = on
	save_settings()


static func set_fullscreen(on: bool) -> void:
	fullscreen = on
	save_settings()
	apply()


static func size_index() -> int:
	var i := SIZES.find(size)
	return i if i >= 0 else 1

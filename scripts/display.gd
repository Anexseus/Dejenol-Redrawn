class_name Display
extends RefCounted
## Skærmindstillinger: opløsning og fuldskærm. Gemmes i user://display.json.
## Brugerfladen skaleres (stretch "canvas_items"), så alt tegnes skarpt i den valgte opløsning.

const PATH := "user://display.json"
const SIZES := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
	Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160)]

static var size := Vector2i(1600, 900)
static var fullscreen := false
## Opskalerede billeder (res://hd, lavet med Real-ESRGAN) i stedet for originalens små.
static var hd := true
## Tavernaen med nyheder og dusører fra Mordor II (en tilføjelse til 1'eren).
static var tavern := true
## Ret originalens fejl: monstrenes forsvar tæller med, når man rammer dem (i originalen 0).
static var fix_mdef := false
## Ret originalens bagvendte giftgas- og sporefælde (høj modstand beskytter). Til = rettet. Fra som standard, som originalen.
static var fix_traps := false
## Flere rettelser af originalens fejl. Alle er fra som standard, så spillet opfører sig som originalen.
## Et monsters besværgelse lægges oven i slagene før den (originalen: erstatter dem, MONSMOD.BAS:2839).
static var fix_mon_spell := false
## En tyv kan også tage tingen på pakkens første plads (originalen: aldrig, MONSMOD.BAS:3351).
static var fix_theft := false
## En ledsagers besværgelse prøves mod monstrets immunitet over for magi (originalen: ledsagerens
## egen, MONSMOD.BAS:2556).
static var fix_comp_spell := false
## En ledsagers forstening prøves mod monstrets Constitution (originalen: ledsagerens egen).
static var fix_comp_stone := false
## Monsterklassen til et rum vælges efter hver klasses egen vægt (originalen: den første klasse
## tæller dobbelt, og resten vejes med klassen før, MONSMOD.BAS:1542-1552).
static var fix_class_odds := false
## En opgivet quest tager de hits tilbage, et niveau giver (originalen: to for lidt af den
## tilfældige del, FRMCTYG.BAS:862-885).
static var fix_forfeit := false
## Gruppen "Original Bugs" i Options: [indstilling, navn, forklaring]. Begge Options-vinduer
## bygger gruppen herfra (bug_fix_checks), så de altid viser de samme indstillinger.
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
## Dybets Herre: en ekstra slutboss på nederste niveau (en tilføjelse; originalen har ingen).
static var boss := true
## Livligere butik: andre eventyrere handler mere med butikken, hver gang gruppen kommer hjem
## fra dybet (en tilføjelse; i originalen kommer der kun lidt nyt, mest efter lang hvile).
static var busy_store := false
## Udstyrets bonusser tæller med, når en ting kræver bestemte evner (fx tomes: Int og Wis 10).
## En afvigelse; originalens fn11B6 bruger kun de naturlige evner. Fra som standard.
static var gear_stats := false
## Ikoner ved genstande i listerne i klassisk udseende (originalen har ingen; moderne har altid).
static var classic_icons := false
## Egne portrætter og ikoner (own_art) i stedet for Mordor II's. Uden Mordor II bruges de altid.
static var own_pics := false
## Monstre som figurer i 3D-gangen under kamp (own_art/monsters), når der findes billeder.
static var monsters3d := true
## Vores egne monsterfigurer som stillbilleder i stedet for originalens illustrationer.
static var own_monster_pics := true
## Kister som 3D-kasser på gulvet i dybet (ellers kun i kistevinduet).
static var chests3d := false
## Lysende hug over monsterfiguren i 3D, når den rammes (vores eget).
static var slash_fx := true
## Store touch-knapper (pile, Fight osv.) i et eget vindue i dungeon – til telefon/tablet.
## Fantasy-brugerflade (own_art/ui): pergament, træ og egne bygningsbilleder. Fra = originalens grå.
static var fantasy_ui := true
## Egne dungeon-teksturer (own_art/dungeon): vægge, gulve, lofter og døre med tema efter dybden.
static var own_dungeon := true
## Moderne udseende: én indstilling for fantasy-brugerflade, egne dungeon-teksturer, egne
## monsterbilleder og monstre i 3D. Fra = originalens udseende.
static var modern := true
static var touch_pad := OS.has_feature("mobile")
## Spørg GitHub om en ny version, når hovedmenuen vises (én gang pr. kørsel).
static var check_updates := true
## Kampfart: 1 = originalens tempo (én runde i sekundet), 2 = dobbelt så hurtigt osv.
static var combat_speed := 1.0
const COMBAT_SPEEDS := [[1.0, "Normal (original)", "Normal (originalen)"], [1.5, "Fast", "Hurtig"],
	[2.0, "Faster", "Hurtigere"], [3.0, "Fastest", "Hurtigst"]]
## Controller-layout: "auto" (skift, når controlleren eller musen bruges), "always" eller "never".
static var pad_layout := "auto"
const PAD_LAYOUTS := [["auto", "Auto", "Auto"], ["always", "Always", "Altid"], ["never", "Never", "Aldrig"]]
## Immersive dybet med mus og tastatur (kun Modern UI): 3D-billedet over hele skærmen og gruppen
## som kort nederst, som i controller-layoutet. Karakterark, taske og kort åbnes med taster.
static var immersive := false
## Knapguiden i dybet (controller-layout): "auto" = toner ud, når man går, og frem igen, når
## man står stille; "always" = altid fremme; "off" = slået fra.
static var pad_guide := "auto"
const PAD_GUIDES := [["auto", "Hide While Walking", "Skjul når man går"], ["always", "Always", "Altid"], ["off", "Off", "Fra"]]
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		# Første gang: største 16:9-størrelse, der passer på skærmen.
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
		# HD er ikke længere en indstilling: egne billeder og pæn filtrering altid; de
		# opskalerede originalbilleder (res://hd) bruges kun, hvis de findes.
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


static func save_settings() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"w": size.x, "h": size.y, "fullscreen": fullscreen, "hd": hd, "tavern": tavern, "fix_mdef": fix_mdef, "fix_traps": fix_traps, "fix_mon_spell": fix_mon_spell, "fix_theft": fix_theft, "fix_comp_spell": fix_comp_spell, "fix_comp_stone": fix_comp_stone, "fix_class_odds": fix_class_odds, "fix_forfeit": fix_forfeit, "boss": boss, "gear_stats": gear_stats, "busy_store": busy_store, "classic_icons": classic_icons, "own_pics": own_pics, "monsters3d": monsters3d, "own_monster_pics": own_monster_pics, "chests3d": chests3d, "slash_fx": slash_fx, "touch_pad": touch_pad, "fantasy_ui": fantasy_ui, "own_dungeon": own_dungeon, "modern": modern, "check_updates": check_updates, "combat_speed": combat_speed, "pad_layout": pad_layout, "pad_guide": pad_guide, "immersive": immersive}))
		f.close()


## Skærmens fulde opløsning (fx 2560×1440). Opløsninger op til den kan vælges.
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
	# Skærmens egen opløsning (fx 1440p på en 1440p-skærm) er større end pladsen uden
	# proceslinjen: så bliver vinduet maksimeret og fylder hele skærmen.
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


## Afkrydsning til Options: Immersive Dungeon (kun med Modern UI).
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


## Afkrydsningsfelterne til gruppen "Original Bugs", i `columns` kolonner (så gruppen ikke
## bliver højere end skærmen).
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
	# Nyt tema med det samme; vinduer, der er bygget, får det fulde look ved næste skærmskift.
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


## Skal genstandslisterne vise ikoner? Altid i moderne, kun efter valg i klassisk.
static func item_icons() -> bool:
	return modern or classic_icons


static func set_combat_speed(v: float) -> void:
	combat_speed = clampf(v, 1.0, 3.0)
	save_settings()


## Sekunder pr. kamprunde med den valgte fart.
static func combat_round_time(base: float) -> float:
	return base / maxf(1.0, combat_speed)


## Vælgeren til Options (både Game Options og hovedmenuens Options).
## Spil-fanen i Options-vinduerne (mus og tastatur): kampfart og de valg, der ændrer reglerne.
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


## Skal skærmene bygges med controller-layoutet nu?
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

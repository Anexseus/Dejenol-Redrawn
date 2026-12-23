extends SceneTree
## Attack and Release of your own companions (monCheckCompAttack): the rules, the companion window,
## the controller sheet and the fight that follows. Screenshots in /tmp/companionattack_*.png.
## Does not need the original's data.
var ok := true
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func check(cond: bool, what: String) -> void:
	if not cond:
		print("FEJL: ", what)
		ok = false
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/companionattack_%s.png" % n)
func _press(btn: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
func _button(from: Node, text: String) -> Button:
	for b in from.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var c: Dictionary = Gm.create_character("Aldric", DBn.RACES.keys()[0], "warrior", stats, "neutral")
	c["max_hp"] = 99999
	c["hp"] = 99999
	Gm.party = [c]
	Gm.roster = {"Aldric": c}
	Gm.depth = 1
	var mk := func(al: int, binding: int) -> Dictionary:
		var m: Dictionary = Gm.make_companion(Gm.monsters_from_groups([[Gm.def_id(DBn.MONSTERS[1][0]), 1]])[0], binding, 0)
		m["ref"] = -1   # so the alignment set here counts as the creature's own
		m["align"] = al
		m["hp"] = 5000
		m["max_hp"] = 5000
		return m

	# --- The rules ---
	var rate := func(al: int, binding: int, mine: String, forced: bool) -> float:
		c["align"] = mine
		var m: Dictionary = mk.call(al, binding)
		var n := 0
		for i in 2000:
			if not Gm.companion_check(c, m, [], forced)["foe"].is_empty():
				n += 1
		return n / 2000.0
	check(rate.call(2, 5, "good", false) == 1.0, "opposite alignment must always turn")
	check(absf(rate.call(2, 5, "neutral", false) - 0.75) < 0.05, "evil must turn 75 %")
	check(absf(rate.call(1, 5, "neutral", false) - 0.15) < 0.04, "neutral must turn 15 %")
	check(rate.call(0, 5, "good", false) == 0.0, "good with good must never turn")
	check(rate.call(2, Gm.FREE_WILL, "good", false) == 0.0, "free will must never turn when released")
	check(rate.call(0, Gm.FREE_WILL, "neutral", true) == 1.0, "an attack must always turn it")
	c["align"] = "neutral"
	var foes := []
	for g in 4:
		var f: Dictionary = mk.call(2, 5)
		f["grp"] = g
		foes.append(f)
	check(Gm.companion_check(c, mk.call(0, 5), foes.slice(0, 1), true)["refused"], "good must refuse to join evil monsters")
	check(Gm.companion_check(c, mk.call(2, 5), foes, true)["refused"], "no room for a fifth group")
	check(not Gm.companion_check(c, mk.call(2, 5), foes.slice(0, 3), true)["foe"].is_empty(), "room for a fourth group")

	# --- Mouse: the window in the dungeon ---
	Dp.pad_layout = "never"
	Gm.goto("dungeon", {})
	await _wait(40)
	var d = main.current
	var sh = d.sheets
	c["align"] = "good"
	var good: Dictionary = mk.call(0, 5)
	c["companions"] = [good]
	d._companion_let_go(c, good, true)
	check(c["companions"].size() == 1 and not d.in_combat, "a good character attacked a good companion")
	c["align"] = "neutral"
	var free: Dictionary = mk.call(1, Gm.FREE_WILL)
	var bound: Dictionary = mk.call(0, 5)
	c["companions"] = [free, bound]
	sh.show_companion(c, free)
	await _wait(3)
	var rel := _button(sh.comp_win, "Release")
	rel.pressed.emit()
	check(c["companions"].size() == 2, "Release must ask first")
	rel.pressed.emit()
	await _wait(3)
	check(c["companions"].size() == 1 and not d.in_combat, "free will must just leave")
	sh.show_companion(c, bound)
	await _wait(3)
	_button(sh.comp_win, "Release").pressed.emit()
	await _wait(3)
	await _shot("window")
	var att := _button(sh.comp_win, "Attack")
	att.pressed.emit()
	check(c["companions"].size() == 1, "Attack must ask first")
	var chests: int = Gm.chests.size() if "chests" in Gm else 0
	att.pressed.emit()
	await _wait(5)
	check(c["companions"].is_empty(), "the attacked companion must leave its owner")
	check(d.in_combat and d.combat.hostile and d.combat.monsters.size() == 1, "the attack must start a hostile fight")
	check(d.combat.monsters[0]["shown"] == Gm.comp_name(bound), "you know what it is")
	if "chests" in Gm:
		check(Gm.chests.size() == chests, "it must not bring a chest")
	# In the middle of the fight another one joins as its own group.
	var second: Dictionary = mk.call(1, 5)
	c["companions"] = [second]
	d._companion_let_go(c, second, true)
	await _wait(3)
	check(d.combat.monsters.size() == 2 and int(d.combat.monsters[1]["grp"]) == 1, "the second must join as a new group")
	await _shot("fight")

	# A new group takes the place of a dead one, so spells (four places) can still reach it.
	var k = d.combat
	for n in 2:
		k.add_foes([mk.call(1, 5)])
	k.monsters[1]["alive"] = false
	k.add_foes([mk.call(1, 5)])
	check(int(k.monsters[4]["grp"]) == 1 and int(k.monsters[1]["grp"]) >= 4, "the new group must take the free place")
	# Two that turn at the same time are two groups.
	k.monsters[0]["alive"] = false
	k.monsters[2]["alive"] = false
	k.add_foes([mk.call(1, 5), mk.call(1, 5)])
	check(k._groups().size() == 4, "two turned companions must be two groups")
	# In a peaceful meeting the offer to join goes away and the text changes.
	k.hostile = false
	k.join_offer = [3]
	k.monsters[3]["alive"] = false
	k._show_actions()
	var calm: String = k.prompt.text
	k.add_foes([mk.call(1, 5)])
	check(k.hostile and k.join_offer.is_empty() and k.prompt.text != calm, "a turned companion must end the peace")

	# A monster's spell that only hurts the companions counts as a strike that hits (for the figures).
	var mage: Dictionary = mk.call(2, 5)
	mage.merge({"mtype": 15, "sflags": 1, "found": 1, "found0": 1, "aflags": 0, "matk": -9999, "glvl": 20, "grp": 0}, true)
	k.monsters = [mage]
	var spell: Dictionary = DBn.SPELLS[DBn.SPELLS.keys()[0]].duplicate(true)
	spell.merge({"mclass": 0, "level": 1, "dmg2": 20, "special": 2, "resist": 0, "pergroup": 0, "effect": 0, "eff": 0}, true)
	DBn.SPELLS["test_spell"] = spell
	if not c.has("ail"):
		c["ail"] = {}
	for i in 12:
		c["ail"]["res%d" % i] = 100
	var landed := [0]
	var count := func(_g: int): landed[0] += 1
	k.monster_landed.connect(count)
	var only_comp := 0
	var wrong := 0
	for i in 200:
		var pal: Dictionary = mk.call(1, 5)
		pal["resist"] = []
		pal["pflags"] = 0
		c["companions"] = [pal]
		c["hp"] = 99999
		landed[0] = 0
		k._group_attack(c, [0])
		if int(pal["hp"]) < 5000 and int(c["hp"]) == 99999:
			only_comp += 1
		if (int(pal["hp"]) < 5000 or int(c["hp"]) < 99999) != (landed[0] > 0):
			wrong += 1
	k.monster_landed.disconnect(count)
	DBn.SPELLS.erase("test_spell")
	c["ail"] = {}
	check(only_comp > 0, "no spell hurt only the companion")
	check(wrong == 0, "%d strikes were reported wrong (%d hurt only the companion)" % [wrong, only_comp])
	print("spells that only hurt the companion: %d" % only_comp)

	# --- Controller: X on the Companions tab ---
	Dp.pad_layout = "always"
	PadS.layout_pad = true
	Gm.goto("dungeon", {})
	await _wait(40)
	d = main.current
	check(not d.in_combat, "new dungeon screen without a fight")
	c["companions"] = [mk.call(2, 5)]
	d._pad_toggle_sheet()
	await _wait(3)
	d.pad_sheet_ui.pad._set_tab("comp")
	await _wait(3)
	await _shot("pad")
	_press(JOY_BUTTON_RIGHT_STICK)
	await _wait(4)
	check(d.pad_sheet_ui.busy(), "R3 must ask first")
	await _shot("pad_release")
	_press(JOY_BUTTON_B)
	await _wait(4)
	check(c["companions"].size() == 1 and d.pad_sheet, "B must cancel")
	_press(JOY_BUTTON_X)
	await _wait(4)
	_press(JOY_BUTTON_DPAD_DOWN)
	await _wait(2)
	_press(JOY_BUTTON_A)
	await _wait(6)
	check(c["companions"].is_empty() and d.in_combat and d.combat.hostile, "X must attack")
	check(not d.pad_sheet, "the sheet must close when the fight starts")
	await _shot("pad_fight")

	# --- Town: no attack, release without risk ---
	var S = load("res://scripts/sheets.gd").new()
	var m3: Dictionary = mk.call(2, 5)
	c["companions"] = [m3]
	check(not S.can_attack(c, m3) and not S.release_risky(m3), "no attack and no risk in town")
	S.let_go(c, m3, false)
	check(c["companions"].is_empty(), "release in town")
	S.free()
	print("OK" if ok else "FAIL")
	quit(0 if ok else 1)

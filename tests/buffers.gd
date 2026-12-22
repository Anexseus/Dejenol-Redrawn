extends SceneTree
## Own buffers per character: right-click in the spell book -> Set Buffer, numbers 1-0 use them (also in
## combat with Shift), and clicking a monster figure selects the group.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _key(code: Key, shift := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code; e.physical_keycode = code; e.pressed = true; e.shift_pressed = shift
	Input.parse_input_event(e)
	await _wait(2)
	var u := InputEventKey.new()
	u.keycode = code; u.physical_keycode = code; u.pressed = false
	Input.parse_input_event(u)
	await _wait(2)
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "FAIL ") + what)
	if not ok: fails += 1
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	# A guild with spells, at a high level.
	var guild := ""
	for g in DBn.GUILDS:
		var types := []
		for sid in DBn.GUILDS[g].get("spells", {}):
			if int(DBn.GUILDS[g]["spells"][sid]) <= 20:
				types.append(String(DBn.SPELLS[sid].get("type", "")))
		if types.has("heal_one") and (types.has("dmg_one") or types.has("dmg_all")):
			guild = g; break
	var stats := {"str": 17, "int": 18, "wis": 18, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], guild, stats, "good")
	var b: Dictionary = Gm.create_character("Bo", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	a["level"] = 20; a["mp"] = 999; a["max_mp"] = 999
	a.erase("buffers")
	Gm.party = [a, b]; Gm.roster = {"Ann": a, "Bo": b}; Gm.active = 0
	var spells: Array = Gm.spells_for(a)
	print("gilde ", guild, " besværgelser ", spells.size())
	# Old characters: the buffers are filled with the shortcuts they had before.
	var bufs: Array = Gm.buffers_of(a)
	_check(bufs.size() == 10 and String(bufs[0].get("kind", "")) == "spell", "gamle karakterer får standard-buffers")
	_check(Gm.buffers_of(b).size() == 10, "anden karakter har sine egne ti")
	# A heal (can be cast outside combat) and a combat spell.
	var heal := ""; var dmg := ""
	for sid in spells:
		var t := String(DBn.SPELLS[sid].get("type", ""))
		if t == "heal_one" and heal == "": heal = sid
		if t in ["dmg_one", "dmg_all"] and int(DBn.SPELLS[sid].get("level", 1)) <= 7 and dmg == "": dmg = sid
	print("heal ", heal, " dmg ", dmg)
	for i in 10: Gm.clear_buffer(a, i)
	# Dungeon
	Gm.depth = 1
	var L: Dictionary = Levels.get_level(1, DBn.MAPS, Gm.level_seed(1), DBn.MAX_DEPTH)
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	Gm.pos = L["up"][0]
	for t in 200:
		var q: Vector2i = Levels.random_floor(L, rng)
		if Levels.flags(L, q) == 0:
			Gm.pos = q
			break
	Gm.goto("dungeon", {})
	await _wait(10)
	var d = main.current
	var sh = d.sheets
	sh._set_otab("spells")
	await _wait(3)
	var sl: ItemList = sh.spell_list
	var row: int = sh.spell_rows.find(heal)
	sl.item_clicked.emit(row, Vector2(20, 10), MOUSE_BUTTON_RIGHT)
	await _wait(3)
	var pm: PopupMenu = null
	for n in sl.get_children():
		if n is PopupMenu: pm = n
	_check(pm != null, "højreklik åbner menu")
	var sub: PopupMenu = pm.get_node_or_null("buffers") if pm else null
	_check(sub != null and sub.item_count == 10, "Set Buffer har ti pladser")
	root.get_texture().get_image().save_png("/tmp/buf_menu.png")
	print("vælger buffer 3"); sub.id_pressed.emit(2)
	print("valgt")
	pm.hide()
	await _wait(3)
	_check(Gm.buffer_index(a, "spell", heal) == 2, "heal ligger på buffer 3")
	_check(String(sh.spell_list.get_item_text(sh.spell_rows.find(heal))).begins_with("[3]"), "spellbogen viser [3]")
	Gm.set_buffer(a, 0, "spell", dmg)
	Gm.set_buffer(a, 4, "spell", heal)
	_check(Gm.buffer_index(a, "spell", heal) == 4 and Gm.buffers_of(a)[2].is_empty(), "flyttes i stedet for at stå to steder")
	Gm.set_buffer(a, 2, "spell", heal)
	sh._set_tab("buffers")
	await _wait(3)
	root.get_texture().get_image().save_png("/tmp/buf_tab.png")
	# Number 3 (without Shift) outside combat: casts heal.
	b["hp"] = 1
	var mp0 := int(a["mp"])
	await _key(KEY_3)
	await _wait(5)
	_check(int(a["mp"]) < mp0, "tast 3 kaster buffer 3 (MP %d -> %d)" % [mp0, int(a["mp"])])
	# An empty buffer gives a message.
	await _key(KEY_9)
	# Combat
	var picks := []
	for i in DBn.MONSTER_LIST.size():
		var nm := String(DBn.MONSTER_LIST[i]["name"])
		if nm in ["Orc", "Troll", "Giant Spider"]: picks.append(i)
	var mons := []
	for g in picks.size():
		for k in 2:
			var m0: Dictionary = DBn.MONSTER_LIST[picks[g]].duplicate(true)
			m0["alive"] = true; m0["grp"] = g; m0["hp"] = 20; m0["engaged"] = true
			mons.append(m0)
	d._start_combat(mons, false)
	var cb = d.combat
	cb.paused = true
	if cb.timer: cb.timer.stop()
	await _wait(12)
	Gm.active = 0
	await _key(KEY_2)
	_check(int(cb.target_grp) == 1, "tast 2 i kamp vælger gruppe 2")
	await _key(KEY_1, true)
	_check(cb.orders.has(0) and String(cb.orders[0].get("spell", "")) == dmg, "Shift+1 i kamp: Ann kaster buffer 1")
	# Click the figure farthest to the right.
	var m3 = d.m3d
	print("figurer: ", m3._groups.size())
	var svc: SubViewportContainer = d.sub.get_parent()
	for g in m3._groups:
		var spr: Sprite3D = m3._groups[g]["sprite"]
		var p: Vector2 = d.camera.unproject_position(spr.global_transform * spr.get_aabb().get_center())
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = p
		svc.gui_input.emit(e)
		await _wait(2)
		_check(int(cb.target_grp) == int(g), "klik på figur %d vælger gruppe %d (fik %d)" % [g, g, int(cb.target_grp)])
	# Click the group's line.
	cb.group_list.meta_clicked.emit("1")
	await _wait(2)
	_check(int(cb.target_grp) == 1, "klik på linje 2 vælger gruppe 2")
	root.get_texture().get_image().save_png("/tmp/buf_combat.png")
	print("FEJL: %d" % fails if fails else "ALT OK")
	quit(1 if fails else 0)

extends PanelContainer
## Combat as in the original: it runs by itself in rounds. Everyone in the party strikes
## automatically; you can ask a person to cast a spell or drink a
## potion instead of the next strike. You flee by walking with the arrow keys;
## sometimes the monsters block the way, and then you have to try again.

signal finished(result: String)
## A monster in group grp strikes now (for the figures in the 3D corridor).
signal monster_acted(grp: int)
## The strike that just began hits (sent right after monster_acted, not when it misses).
signal monster_landed(grp: int)
## A monster in the group took damage (for the slash effect in the 3D corridor).
signal monster_hurt(grp: int, kind: String)

const MonsterView := preload("res://scripts/monster_view.gd")

var log_fn: Callable
var refresh_fn: Callable

var monsters: Array = []
var is_boss := false
## The monster attacking right now: if it kills someone, it goes into the library.
var _attacker: Dictionary = {}
var actor := -1
var queue: Array = []
var defending := {}
var first_actor := -1
var shield := 0
## Orders for the next round: index in the party -> action.
var orders := {}
var focus := -1
var round_no := 0
var paused := false
var timer: Timer
var _held := false   # is the timer set to a longer wait by hold_round?
var menu_open := false
var last_flee_ms := 0
## The monsters only attack when they are hostile. The party only strikes once Fight (F) has been pressed.
var hostile := true
var fighting := false
## Each character's choice as in the original's Party window: "none", "fight" or "defend".
var modes := {}
## Characters the game itself put in defence because they had no weapon (see _do_attack).
var _no_weapon := {}
## The monster group the party fights (chosen with 1-4).
var target_grp := -1
## Gold taken back from killed thieves in this fight (shared at the victory).
var recovered := 0
## Characters busy opening the chest in the middle of combat: index -> rounds left.
var opening := {}
var open_fn: Callable
## Teleport is also cast in combat (CastGate: Teleport and Cure Paralysis work in both places); the dungeon
## asks for the coordinates and moves the party away from the fight.
var teleport_fn: Callable
## Friendly monsters can offer to join you (J): index in the group.
var join_offer: Array = []
## The name of those offering to join (also shown in the 3D view).
var join_name := ""
const ROUND_TIME := 1.0  # the original's timCombat: one round per second (mc01B0 = 1000 ms)

var view: Control
var mood_icon: TextureRect
var chest_icon: TextureRect
var pics: HBoxContainer
var group_list: RichTextLabel
var status_lbl: Label
var trap_lbl: Label
var trap_box: PanelContainer
var chest: Dictionary = {}
var prompt: Label
var buttons: HFlowContainer
## Top part (icon, group list, status) and bottom part (prompt, buttons). The Fantasy UI
## moves them above and below the 3D window.
var header: VBoxContainer
var _top: HBoxContainer
var _list_panel: PanelContainer
var footer: VBoxContainer


func _ready() -> void:
	visible = false
	var style := StyleBoxEmpty.new()
	style.set_content_margin_all(6)
	add_theme_stylebox_override("panel", style)

	var box := UI.vbox(4)
	add_child(box)
	header = UI.vbox(4)
	box.add_child(header)
	# At the top like in the original: hostile/friendly icon, one picture per group, the chest.
	var top := UI.hbox(6)
	_top = top
	header.add_child(top)
	mood_icon = TextureRect.new()
	_icon_rect(mood_icon, 45)
	top.add_child(mood_icon)
	pics = UI.hbox(2)
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(UI.expand(pics))
	chest_icon = TextureRect.new()
	_icon_rect(chest_icon, 45)
	top.add_child(chest_icon)
	# Yellow list of the groups; "+" marks the group being fought.
	var lp := PanelContainer.new()
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(1.0, 1.0, 0.86)
	ls.set_border_width_all(1)
	ls.border_color = UI.SHADOW
	ls.set_content_margin_all(4)
	lp.add_theme_stylebox_override("panel", UI.skinned_or("field", ls))
	_list_panel = lp
	header.add_child(lp)
	group_list = RichTextLabel.new()
	group_list.bbcode_enabled = true
	group_list.fit_content = true
	group_list.scroll_active = false
	group_list.add_theme_font_size_override("normal_font_size", 14)
	group_list.add_theme_color_override("default_color", Color(0.55, 0.0, 0.0))
	# Click a group's line to go after it.
	group_list.meta_underlined = false
	group_list.meta_clicked.connect(func(meta: Variant): select_group(int(str(meta))))
	lp.add_child(group_list)
	status_lbl = UI.label("", 15, Color(0.7, 0.0, 0.0))
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(status_lbl)
	trap_lbl = UI.label("", 13)
	trap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tp := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(1.0, 1.0, 0.75)
	ts.set_content_margin_all(2)
	tp.add_theme_stylebox_override("panel", ts)
	tp.add_child(trap_lbl)
	trap_box = tp
	header.add_child(tp)
	view = MonsterView.new()
	view.visible = false
	box.add_child(view)
	# The buttons sit at the bottom of the window, so there is room for the monsters at the top.
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(push)
	footer = UI.vbox(4)
	box.add_child(footer)
	prompt = UI.label("", 14, UI.GOLD)
	footer.add_child(prompt)
	buttons = HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 5)
	buttons.add_theme_constant_override("v_separation", 5)
	footer.add_child(buttons)
	timer = Timer.new()
	timer.wait_time = Display.combat_round_time(ROUND_TIME)
	timer.timeout.connect(_on_tick)
	add_child(timer)


func start(mons: Array, boss: bool, room_chest: Dictionary = {}) -> void:
	monsters = mons
	is_boss = boss
	chest = room_chest
	status_lbl.text = ""
	shield = 0
	recovered = 0
	view.set("monsters", monsters)
	view.queue_redraw()
	visible = true
	_identify_groups()
	var parts := []
	for g in _groups():
		parts.append(_group_name(g))
	if not monsters.is_empty():
		Sound.monster_cry(monsters[0], boss)
	fighting = false
	modes = {}
	# The orders are cleared here and not in _begin_round: otherwise a spell as Combat Setting was
	# set as an order by _apply_defaults and deleted again at once when combat started hostile.
	orders.clear()
	_no_weapon = {}
	opening = {}
	join_offer = []
	target_grp = -1
	# In the original the monsters are not engaged from the start; every second they may choose to attack.
	hostile = boss or (not monsters.is_empty() and bool(monsters[0].get("engaged", false)))
	var lead := Game.active_char()
	if not boss and not hostile and lead.has("name"):
		var n_join := Game.join_offer_count(monsters, lead)
		if n_join > 0:
			var g0 := _groups()
			if not g0.is_empty():
				var members: Array = g0[0][1]
				join_offer = members.slice(0, mini(n_join, members.size()))
	if hostile:
		_apply_defaults()
	else:
		modes = {}
		fighting = false
	if boss:
		log_fn.call(Lang.t("[color=#800080]Dybets Herre rejser sig foran jer! Der er ingen vej tilbage.[/color]"))
	elif hostile:
		log_fn.call(Lang.t("[color=#b05000]I bliver angrebet: %s![/color]") % ", ".join(parts))
	else:
		log_fn.call(Lang.t("[color=#006000]I møder %s. Tryk A for at angribe, eller gå videre.[/color]" if UI.pad_ui
			else "[color=#006000]I møder %s. Tryk F for at angribe, eller gå videre.[/color]") % ", ".join(parts))
		if not join_offer.is_empty():
			join_name = _join_label()
			if UI.pad_ui:
				log_fn.call(Lang.t("[color=#006000]%s tilbyder at slutte sig til jer! Tryk R3 for at tage imod.[/color]")
					% join_name)
			else:
				log_fn.call(Lang.t("[color=#006000]%s tilbyder at slutte sig til jer! Tryk J for at tage imod.[/color]")
					% join_name)
	_begin_round()


## Changing the look in the middle of combat: the combat state is saved and carried over to the new screen.
func snapshot() -> Dictionary:
	return {"monsters": monsters, "is_boss": is_boss, "chest": chest, "hostile": hostile,
		"fighting": fighting, "modes": modes.duplicate(true), "join_offer": join_offer.duplicate(),
		"join_name": join_name, "target_grp": target_grp, "shield": shield, "recovered": recovered,
		"defending": defending.duplicate(true), "last_flee_ms": last_flee_ms,
		"orders": orders.duplicate(true)}


## Continue a fight from snapshot() without starting over (no new messages or offers).
func resume(st: Dictionary) -> void:
	monsters = st["monsters"]
	is_boss = bool(st["is_boss"])
	chest = st["chest"]
	hostile = bool(st["hostile"])
	fighting = bool(st["fighting"])
	modes = st["modes"]
	join_offer = st["join_offer"]
	join_name = String(st["join_name"])
	target_grp = int(st["target_grp"])
	shield = int(st["shield"])
	recovered = int(st["recovered"])
	defending = st["defending"]
	last_flee_ms = int(st["last_flee_ms"])
	# The orders come along (standing spells, and drinks already taken out of the bag).
	orders = (st.get("orders", {}) as Dictionary).duplicate(true)
	opening = {}
	status_lbl.text = ""
	view.set("monsters", monsters)
	view.queue_redraw()
	visible = true
	_begin_round()


func _begin_round() -> void:
	focus = -1
	round_no = 0
	paused = false
	menu_open = false
	_held = false
	_show_actions()
	_refresh_view()
	timer.start(Display.combat_round_time(ROUND_TIME))


## A monster walks over to the party (monster_sprites_3d.gd): the next round comes in `s` seconds at
## the earliest, so the first blows fall when it has arrived.
func hold_round(s: float) -> void:
	if visible and not paused and not timer.is_stopped() and timer.time_left < s:
		timer.start(s)
		_held = true


func _on_tick() -> void:
	var round_time := Display.combat_round_time(ROUND_TIME)
	if _held:
		_held = false
		timer.start(round_time)
	elif not is_equal_approx(timer.wait_time, round_time):
		# Combat speed changed in Options in the middle of the fight: it applies from the next round.
		timer.start(round_time)
	if not visible or paused:
		return
	_resolve_round(false)


## F / D / Space for the selected character, like in the original.
func set_mode(i: int, m: String) -> void:
	if not visible or i < 0 or i >= Game.party.size():
		return
	modes[i] = m
	_no_weapon.erase(i)
	opening.erase(i)
	var nm := String(Game.party[i]["name"])
	match m:
		"fight":
			log_fn.call(Lang.t("%s går til angreb!") % nm)
		"defend":
			log_fn.call(Lang.t("%s står i forsvar.") % nm)
		_:
			log_fn.call(Lang.t("%s holder op med at kæmpe.") % nm)
	_update_fighting()
	_show_actions()
	refresh_fn.call()


func mode_of(i: int) -> String:
	return String(modes.get(i, "none"))


func toggle_fight() -> void:
	var i := Game.active
	set_mode(i, "none" if mode_of(i) == "fight" else "fight")


func all_fight() -> void:
	for i in Game.party.size():
		if Game.party[i]["alive"]:
			modes[i] = "fight"
	log_fn.call(Lang.t("Hele gruppen går til angreb!"))
	_update_fighting()
	_show_actions()
	refresh_fn.call()


## When the monsters attack, each character gets their Combat Setting as an order (ApplyDefaultOrders).
## A new character is set to Fight (CHARCREA.BAS:239), so the party strikes again by itself.
func _apply_defaults() -> void:
	for pi in Game.party.size():
		if modes.has(pi) or not Game.party[pi]["alive"]:
			continue
		var dm := String(Game.party[pi].get("default_mode", "fight"))
		# A spell as Combat Setting becomes a standing order (MULTIMOD.BAS:176-185).
		if dm.begins_with("spell:"):
			var sid := dm.substr(6)
			if DB.SPELLS.has(sid) and Game.spells_for(Game.party[pi]).has(sid) and not orders.has(pi):
				var keep := actor
				queue_entry({"m": pi, "kind": "spell", "id": sid})
				actor = keep
			# If the cast is refused (anti-magic, Non-Combat, forgotten spell), they strike instead:
			# "sub102F l003A, mc0068" (MULTIMOD.BAS:181, OpenDejenol DungeonWindow.CombatSettingSpell).
			if not orders.has(pi):
				modes[pi] = "fight"
			continue
		if dm != "none":
			modes[pi] = dm
	_update_fighting()


## The Combat Setting was changed in the middle of the fight (combat choice under X): applies right away if
## the monsters have attacked. A drink that was taken out of the bag is put back.
func default_changed(i: int) -> void:
	if not visible or not hostile or i < 0 or i >= Game.party.size():
		return
	modes.erase(i)
	opening.erase(i)
	_cancel_order(i)
	_apply_defaults()
	_show_actions()
	refresh_fn.call()


func _update_fighting() -> void:
	fighting = false
	for i in modes:
		if String(modes[i]) == "fight":
			fighting = true


## The orders by name, so they can be put back when the dead leave the party and the numbers shift.
func _modes_by_name() -> Dictionary:
	var out := {}
	for i in modes:
		if int(i) < Game.party.size():
			out[String(Game.party[int(i)]["name"])] = modes[i]
	return out


## The orders by name (like _modes_by_name). If the target is a party member (healing, Protect,
## resurrection, drink), it is also remembered by name, because the numbers shift.
func _orders_by_name() -> Dictionary:
	var out := {}
	for i in orders:
		if int(i) >= Game.party.size():
			continue
		var a: Dictionary = (orders[i] as Dictionary).duplicate(true)
		if _targets_member(a):
			var t := int(a.get("target", -1))
			a["target_name"] = String(Game.party[t]["name"]) if t >= 0 and t < Game.party.size() else ""
		out[String(Game.party[int(i)]["name"])] = a
	return out


func _targets_member(a: Dictionary) -> bool:
	if String(a.get("kind", "")) == "potion":
		return true
	var sid := String(a.get("spell", ""))
	return sid != "" and DB.SPELLS.has(sid) \
		and String(DB.SPELLS[sid].get("type", "")) in ["heal_one", "revive", "protect"]


func _restore_orders(by_name: Dictionary) -> void:
	orders = {}
	for i in Game.party.size():
		var nm := String(Game.party[i]["name"])
		if not by_name.has(nm):
			continue
		var a: Dictionary = by_name[nm]
		a["actor"] = i
		if a.has("target_name"):
			var t := -1
			for j in Game.party.size():
				if String(Game.party[j]["name"]) == String(a["target_name"]):
					t = j
			a.erase("target_name")
			# The target has left the party: the most badly wounded instead (as when the order was given).
			a["target"] = t if t >= 0 else Game.most_hurt()
		orders[i] = a


## The party gets smaller outside the combat round itself (a pit or a chute on a step
## during combat): remember the orders by name before, and put them back after, because the numbers shift.
func orders_snapshot() -> Array:
	return [_modes_by_name(), _orders_by_name()]


func orders_restore(saved: Array) -> void:
	if saved.size() != 2:
		return
	opening.clear()
	_restore_orders(saved[1])
	_restore_modes(saved[0])


## The party has been moved out of the room in the middle of combat (teleport square or chute): the fight ends,
## and the monsters stay in their room, as when you walk away from them.
func carried_off() -> void:
	if not visible:
		return
	log_fn.call(Lang.t("I går fra monstrene."))
	_end("flee")


func _restore_modes(by_name: Dictionary) -> void:
	modes = {}
	for i in Game.party.size():
		var nm := String(Game.party[i]["name"])
		if by_name.has(nm):
			modes[i] = by_name[nm]
	if hostile:
		_apply_defaults()
	_update_fighting()


## Click on a monster figure in the 3D corridor: select the group with this grp number.
func select_grp(grp: int) -> void:
	var gs := _groups()
	for k in gs.size():
		if int(gs[k][0]) == grp:
			select_group(k)
			return


## Select monster group no. n (0-3) in the list (click on the monster or the group's line).
func select_group(n: int) -> void:
	var gs := _groups()
	if n < 0 or n >= gs.size():
		return
	target_grp = int(gs[n][0])
	log_fn.call(Lang.t("I går efter gruppe %d: %s.") % [n + 1, _group_name(gs[n])])
	_refresh_view()


## O in the middle of combat: the selected character starts opening the chest. It takes a few
## rounds (faster with high DEX) and makes the character much easier to hit.
func start_opening(i: int) -> void:
	if not visible or i < 0 or i >= Game.party.size():
		return
	var c: Dictionary = Game.party[i]
	var here := Game.chest_at(Game.depth, Game.pos)
	var rounds := Game.opening_rounds(c, int(here.get("glvl", 1)))
	opening[i] = rounds
	modes[i] = "none"
	_update_fighting()
	_provoke()
	log_fn.call("Opening Chest (%d round(s) to go) – %s." % [rounds, c["name"]])
	_show_actions()


func _toggle_pause() -> void:
	paused = not paused
	_show_actions()


## Used by the dungeon when an arrow key is pressed in the middle of combat.
## Returns true if the party got past the monsters.
## There is no flee command in the original: you just walk off the square. If you leave the room,
## each hostile group may strike once (AttackChance, Dex against Dex), and then you are gone.
func try_flee() -> bool:
	if not visible:
		return true
	if is_boss:
		log_fn.call(Lang.t("[color=#800080]Der er ingen vej forbi Dybets Herre![/color]"))
		return false
	if Game.is_paralyzed(Game.active_char()):
		log_fn.call(Lang.t("%s er lammet og kan ikke gå.") % Game.active_char()["name"])
		return false
	if hostile:
		_monsters_turn(true)
		refresh_fn.call()
		if Game.party_dead():
			log_fn.call(Lang.t("[color=#c00000]Hele gruppen er faldet...[/color]"))
			_end("dead")
			return false
		var fallen := Game.drop_dead()
		if not fallen.is_empty():
			log_fn.call(Lang.t("[color=#c00000]%s er død. Liget ligger her.[/color]") % ", ".join(fallen))
	log_fn.call(Lang.t("I går fra monstrene."))
	_end("flee")
	return true


## Fantasy UI above the 3D window: icon, group list and chest in one row, without pictures.
func make_compact() -> void:
	pics.visible = false
	_list_panel.reparent(_top)
	_top.move_child(_list_panel, 1)
	_list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_panel.self_modulate = Color(1, 1, 1, 0.85)
	_list_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_rect(mood_icon, 36)
	_icon_rect(chest_icon, 36)
	mood_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	chest_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _icon_rect(t: TextureRect, side: int) -> void:
	t.custom_minimum_size = Vector2(side, side)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if Display.hd else CanvasItem.TEXTURE_FILTER_NEAREST


## The groups in order: [[group number, [index...]], ...] (living only).
func _groups() -> Array:
	var by := {}
	var order := []
	for i in monsters.size():
		var m: Dictionary = monsters[i]
		if not m["alive"]:
			continue
		var g := int(m.get("grp", 0))
		if not by.has(g):
			by[g] = []
			order.append(g)
		by[g].append(i)
	order.sort()
	var out := []
	for g in order:
		out.append([g, by[g]])
	return out


## What the party thinks the monsters are: in fog only the class, otherwise maybe a related monster.
func _identify_groups() -> void:
	var lead := Game.active_char()
	var done := {}
	for m in monsters:
		if bool(m.get("was_comp", false)):
			continue
		var g := int(m.get("grp", 0))
		if not done.has(g):
			var seen := Game.known_as(m, lead) if not is_boss else String(m["name"])
			done[g] = [seen, Game.in_fog and not is_boss]
			# The library: only a group you see for what it is (sub06FE: Ref = KnownAs).
			if not is_boss and seen == String(m["name"]) and not done[g][1]:
				var n := 0
				for m2 in monsters:
					if int(m2.get("grp", 0)) == g:
						n += 1
				Game.lib_file_monster(m, lead, n, false)
		m["shown"] = done[g][0]
		m["fogged"] = done[g][1]


## Every fourth second: maybe you see what the group really is.
func _id_tick(lead: Dictionary = {}) -> void:
	if lead.is_empty():
		lead = Game.active_char()
	if not lead.has("name") or not lead["alive"]:
		return
	var told := {}
	for i in _alive_monsters():
		var m: Dictionary = monsters[i]
		var g := int(m.get("grp", 0))
		if told.has(g):
			continue
		var changed := false
		if bool(m.get("fogged", false)) and Game.rng.randf() * 100.0 < Game.recognise_chance(lead):
			changed = true
		if String(m.get("shown", m["name"])) != String(m["name"]) \
				and Game.rng.randi_range(0, 99) + 1 < Game.rename_chance(lead):
			changed = true
		if changed:
			told[g] = true
			var n := 0
			for m2 in monsters:
				if int(m2.get("grp", 0)) == g:
					m2["shown"] = m2["name"]
					m2["fogged"] = false
					n += 1
			Game.lib_file_monster(m, lead, n, false)
			_refresh_view()
			log_fn.call("%s properly identified the monster(s) in group %d as %s." % [
				"You" if lead == Game.party[0] else "\"%s\"" % lead["name"], g + 1, _mn(m)])


func _mn(m: Dictionary) -> String:
	if Game.monster_invisible(m) and not Game.sees_invisible(Game.active_char()):
		return Lang.msg("Unseen Monster")
	if bool(m.get("fogged", false)):
		return Game.monster_group_name(m)
	return String(m.get("shown", m["name"]))


## The name in a join offer: "Scavenger (1 of 3)", when only some of the group want to come along.
func _join_label() -> String:
	if join_offer.is_empty():
		return ""
	var m: Dictionary = monsters[int(join_offer[0])]
	var g := int(m.get("grp", 0))
	var total := 0
	for x in monsters:
		if x["alive"] and int(x.get("grp", 0)) == g:
			total += 1
	var nm := _mn(m)
	var n := join_offer.size()
	if n >= total:
		return nm if n == 1 else "%d %s" % [n, Game.monster_plural(nm)]
	return Lang.t("%s (%d af %d)") % [nm, n, total]


func _group_name(g: Array) -> String:
	var idx: Array = g[1]
	var nm := _mn(monsters[int(idx[0])])
	if idx.size() > 1:
		nm = Game.monster_plural(nm)
	return "%d %s" % [idx.size(), nm]


## The group being fought: the selected one (1-4), otherwise the front one.
## You can only fight one group at a time.
func _front() -> Array:
	var gs := _groups()
	for g in gs:
		if int(g[0]) == target_grp:
			return g[1]
	return gs[0][1] if not gs.is_empty() else []


func _refresh_view() -> void:
	mood_icon.texture = MordorPics.ui_texture("skull" if hostile else "peace")
	UI.clear(pics)
	# The monsters already stand as figures in the 3D corridor, so the picture here is not needed.
	pics.visible = not (UI.skinned and Display.monsters3d)
	var gs := _groups()
	for g in gs:
		var m: Dictionary = monsters[int(g[1][0])]
		var tex := MordorPics.monster_texture(m)
		if tex != null:
			var tr := TextureRect.new()
			_icon_rect(tr, 112)
			tr.texture = tex
			# Tap a monster to go after that group (like 1-4).
			tr.mouse_filter = Control.MOUSE_FILTER_STOP
			tr.tooltip_text = _group_name(g)
			var gi := gs.find(g)
			tr.gui_input.connect(func(ev: InputEvent):
				var mb := ev as InputEventMouseButton
				if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					select_group(gi))
			pics.add_child(tr)
		else:
			var mv := MonsterView.new()
			mv.set("compact", true)
			mv.custom_minimum_size = Vector2(112, 112)
			mv.set("monsters", [m])
			pics.add_child(mv)
	var lines := []
	var tgt := _front()
	for k in gs.size():
		var mark := "[color=#0000c0]+[/color] " if not tgt.is_empty() and gs[k][1] == tgt else "   "
		lines.append("[url=%d]%s%d. %s[/url]" % [k, mark, int(gs[k][0]) + 1, _group_name(gs[k])])
	group_list.text = "\n".join(lines)
	var live := chest if not chest.is_empty() and Game.chests.values().has(chest) else {}
	if live.is_empty():
		chest_icon.texture = null
		trap_box.visible = false
	else:
		var icon := "locked" if bool(live["locked"]) else ("chest" if int(live["kind"]) == 2 else "box")
		chest_icon.texture = MordorPics.ui_texture(icon)
		trap_box.visible = true
		trap_lbl.text = Game.trap_display(Game.active_char(), live) if Game.active_char().has("name") else ""


func _alive_monsters() -> Array:
	var out := []
	for i in monsters.size():
		if monsters[i]["alive"]:
			out.append(i)
	return out


func _add(text: String, cb: Callable, enabled: bool = true) -> void:
	var b := UI.button(text, cb)
	# Smaller buttons than in the rest of the game, so they take up less room in the combat window.
	b.add_theme_font_size_override("font_size", 12)
	b.custom_minimum_size = Vector2(0, 24)
	b.disabled = not enabled
	buttons.add_child(b)


## In the controller layout the guide on the right shows the buttons, so no keys are named here.
func _show_actions() -> void:
	menu_open = false
	actor = -1
	UI.clear(buttons)
	if paused:
		prompt.text = Lang.t("Kampen er sat på pause.")
	elif not hostile:
		prompt.text = Lang.t("Venlige monstre." if UI.pad_ui
			else "Venlige monstre. F = angrib, gå videre for at lade dem være.")
	elif fighting:
		prompt.text = "" if UI.pad_ui \
			else Lang.t("I kæmper. 1-4 eller klik på et monster = vælg gruppe, piletaster = flygt.")
	else:
		prompt.text = Lang.t("I bliver angrebet!")
	_add("Fight (F)", toggle_fight)
	_add("Defend (G)", func(): set_mode(Game.active, "defend"))
	_add(Lang.t("Stop (Mellemrum)"), func(): set_mode(Game.active, "none"))
	if Game.party.size() > 1:
		_add(Lang.t("Alle: Kæmp"), all_fight)
	if not join_offer.is_empty():
		_add("Join (J)", accept_join)
	for i in Game.party.size():
		var c: Dictionary = Game.party[i]
		if not c["alive"]:
			continue
		var txt := ("> " if i == Game.active else "") + String(c["name"]) + ": "
		if opening.has(i):
			txt += Lang.t("åbner kiste (%d)") % int(opening[i])
		elif orders.has(i):
			txt += _order_text(orders[i])
		else:
			txt += {"fight": "Fight", "defend": "Defend"}.get(mode_of(i), "None")
		_add(txt, _member_menu.bind(i))
	_add(Lang.t("Fortsæt") if paused else "Pause", _toggle_pause)


func _order_text(a: Dictionary) -> String:
	match String(a["kind"]):
		"spell":
			return String(DB.SPELLS[a["spell"]]["name"])
		"potion", "item":
			return String(DB.ITEMS[a["item"]]["name"])
		"defend":
			return Lang.t("forsvar")
	return Lang.t("angreb")


func _cycle_focus() -> void:
	var alive := _alive_monsters()
	var idx := alive.find(focus)
	focus = alive[(idx + 1) % alive.size()] if idx + 1 < alive.size() else -1
	_show_actions()


## Menu for one person: what should they do instead of the next strike?
func _member_menu(i: int) -> void:
	actor = i
	menu_open = true
	UI.clear(buttons)
	var c: Dictionary = Game.party[i]
	prompt.text = Lang.t("%s (liv %d/%d, mana %d):") % [c["name"], c["hp"], c["max_hp"], c["mp"]]
	if not _combat_spells(c).is_empty():
		_add(Lang.t("Trylle"), _show_spells)
	if _drinkables().size() > 0:
		_add(Lang.t("Eliksir"), _show_potions)
	_add(Lang.t("Forsvar"), _queue_defend)
	if orders.has(i):
		_add(Lang.t("Angrib igen"), func():
			_cancel_order(i)
			_show_actions())
	_add(Lang.t("Tilbage"), _show_actions)


func _choose_monster(cb: Callable) -> void:
	var alive := _front()
	if alive.size() == 1:
		cb.call(alive[0])
		return
	UI.clear(buttons)
	prompt.text = Lang.t("Vælg mål:")
	for i in alive:
		var m: Dictionary = monsters[i]
		_add("%d. %s (%d/%d)" % [i + 1, _mn(m), m["hp"], m["max_hp"]], cb.bind(i))
	_add(Lang.t("Tilbage"), _show_actions)


func _choose_member(cb: Callable) -> void:
	UI.clear(buttons)
	prompt.text = Lang.t("Hvem?")
	for i in Game.party.size():
		var c: Dictionary = Game.party[i]
		if c["alive"]:
			_add(Lang.t("%s (liv %d/%d)") % [c["name"], c["hp"], c["max_hp"]], cb.bind(i))
	_add(Lang.t("Tilbage"), _show_actions)


func _choose_dead(cb: Callable) -> void:
	UI.clear(buttons)
	prompt.text = Lang.t("Hvem skal kaldes tilbage?")
	var any := false
	for i in Game.party.size():
		var c: Dictionary = Game.party[i]
		if not c["alive"]:
			any = true
			_add(String(c["name"]), cb.bind(i))
	if not any:
		prompt.text = Lang.t("Ingen i gruppen er faldet.")
	_add(Lang.t("Tilbage"), _show_actions)


func _show_spells() -> void:
	UI.clear(buttons)
	var c: Dictionary = Game.party[actor]
	prompt.text = Lang.t("%s har %d mana. Vælg besværgelse:") % [c["name"], c["mp"]]
	for sid in _combat_spells(c):
		var sp: Dictionary = DB.SPELLS[sid]
		var ok := int(c["mp"]) >= Game.spell_cost(c, sp)
		_add(Lang.t("%s (%d mana)") % [sp["name"], Game.spell_cost(c, sp)], _pick_spell.bind(sid), ok)
	_add(Lang.t("Tilbage"), _show_actions)


## The manual: COMBAT spells only in combat; NON-COMBAT (healing, protection,
## resurrection) only when there are no hostile monsters.
const COMBAT_TYPES := ["dmg_one", "dmg_all", "banish", "cure_par", "charm"]


func _combat_spells(c: Dictionary) -> Array:
	var out := []
	if Game.anti_magic:
		return out
	for sid in Game.spells_for(c):
		var t := String(DB.SPELLS[sid].get("type", ""))
		if t == "teleport" and teleport_fn.is_valid():
			out.append(sid)
			continue
		if t in ["unlock", "revive", "teleport", "displace", "passwall", "detect_rock", "depth", "direction",
				"resist", "cure", "set_sanctuary", "sanctuary", "soul_search", "retrieve_soul", "bind", "bind_life",
				"invisible", "see_invisible", "invisible_all", "fate"]:
			continue
		if hostile and not t in COMBAT_TYPES:
			continue
		out.append(sid)
	return out


func _pick_spell(sid: String) -> void:
	var t: String = DB.SPELLS[sid]["type"]
	match t:
		"dmg_one", "charm":
			_choose_monster(func(target): _queue({"kind": "spell", "spell": sid, "target": target}))
		"heal_one", "protect":
			_choose_member(func(target): _queue({"kind": "spell", "spell": sid, "target": target}))
		"revive":
			_choose_dead(func(target): _queue({"kind": "spell", "spell": sid, "target": target}))
		"teleport":
			if teleport_fn.is_valid():
				teleport_fn.call({"m": actor, "kind": "spell", "id": sid})
		_:
			_queue({"kind": "spell", "spell": sid, "target": -1})


func _show_potions() -> void:
	UI.clear(buttons)
	prompt.text = Lang.t("Hvilken eliksir?")
	for id in _drinkables():
		if Game.is_drinkable(id):
			_add("%s (x%d)" % [DB.ITEMS[id]["name"], Game.bag_count(id)], _pick_potion.bind(id))
		else:
			var k: int = Game.party[actor]["bag"].find(id)
			_add(Game.item_label(id) + Game.charge_suffix(Game.party[actor], k), func():
				queue_entry({"m": actor, "kind": "item", "id": id, "slot": ""})
				_show_actions())
	_add(Lang.t("Tilbage"), _show_actions)


func _drinkables() -> Array:
	var out := []
	for id in Game.bag:
		if Game.is_drinkable(id) and not out.has(id):
			out.append(id)
	# Potions and other items with a spell in the selected person's bag.
	var who: Dictionary = Game.party[clampi(actor, 0, Game.party.size() - 1)] if not Game.party.is_empty() else {}
	for id in who.get("bag", []):
		var sid := String(id)
		if not out.has(sid) and DB.ITEMS.has(sid) and Game.item_spell(sid) != "" and not Game.must_equip_to_use(sid):
			out.append(sid)
	return out


func _pick_potion(id: String) -> void:
	_choose_member(func(target):
		Game.bag.remove_at(Game.bag.find(id))
		_queue({"kind": "potion", "item": id, "target": target}))


## Hotkeys 1-10 (like the original's "Buffers"): queue a spell or
## potion for a given person, with a sensible target.
func queue_entry(e: Dictionary) -> void:
	if not visible:
		return
	actor = int(e["m"])
	if String(e["kind"]) == "item":
		var ic: Dictionary = Game.party[actor]
		var iid := String(e["id"])
		var ik := int(e.get("k", -1))
		var prob := Game.item_use_problem(ic, iid, String(e.get("slot", "")), ik)
		if prob != "":
			log_fn.call(prob)
			return
		var isid := Game.item_spell(iid)
		var ity := String(DB.SPELLS[isid].get("type", "")) if isid != "" else ""
		# Anti-magic also stops an item with a spell (MAINMOD2.BAS:512-526 is not skipped
		# for items; OpenDejenol Combat.RoundCheckCast). No charge is used.
		if isid != "" and Game.anti_magic:
			log_fn.call(Lang.t("Antimagisk område! Her kan der ikke kastes besværgelser."))
			return
		if isid != "" and not ity in ["dmg_one", "dmg_all", "banish", "charm", "cure_par", "heal_one", "heal_all", "protect"]:
			log_fn.call("%s cannot be used in combat." % DB.ITEMS[iid]["name"])
			return
		# The Non-Combat block also applies to items once the monsters have attacked (CastGate.cs:117).
		if hostile and ity in ["heal_one", "heal_all", "protect"]:
			log_fn.call("\"%s\" is a Non-Combat Spell!" % DB.SPELLS[isid]["name"])
			return
		var it_t := _retarget(-1) if ity in ["dmg_one", "charm"] else (Game.most_hurt() if ity == "heal_one" else -1)
		_queue({"kind": "item", "item": iid, "slot": String(e.get("slot", "")), "k": ik, "spell": isid, "target": it_t})
		log_fn.call(Lang.t("%s gør klar til %s.") % [ic["name"], DB.ITEMS[iid]["name"]])
		return
	if String(e["kind"]) == "potion":
		var id := String(e["id"])
		if not Game.bag.has(id):
			return
		Game.bag.remove_at(Game.bag.find(id))
		_queue({"kind": "potion", "item": id, "target": Game.most_hurt()})
		return
	var sid := String(e["id"])
	var stype := String(DB.SPELLS[sid]["type"])
	if Game.anti_magic:
		log_fn.call(Lang.t("Antimagisk område! Her kan der ikke kastes besværgelser."))
		return
	if stype == "teleport" and teleport_fn.is_valid():
		teleport_fn.call(e)
		return
	if (hostile and not stype in COMBAT_TYPES) or stype in ["teleport", "displace", "passwall", "detect_rock",
			"depth", "direction", "resist", "cure", "set_sanctuary", "sanctuary", "soul_search", "retrieve_soul", "bind", "bind_life",
				"invisible", "see_invisible", "invisible_all", "fate"]:
		log_fn.call(Lang.t("%s er ikke en kampbesværgelse – den kan ikke bruges mod fjendtlige monstre.") % DB.SPELLS[sid]["name"])
		return
	if stype == "revive":
		log_fn.call(Lang.t("Genoplivning kan ikke ske under kamp."))
		return
	# mc014C: above level 7 it takes too long against monsters that have not attacked (CastGate.cs).
	if not hostile and stype in COMBAT_TYPES and int(DB.SPELLS[sid].get("level", 1)) > 7:
		log_fn.call("\"%s\" Takes too long to throw when peaced, %s." % [DB.SPELLS[sid]["name"], Game.party[int(e["m"])]["name"]])
		return
	var t := -1
	match stype:
		"dmg_one", "charm":
			t = _retarget(-1)
		"heal_one":
			t = Game.most_hurt()
		"revive":
			t = Game.first_dead()
			if t < 0:
				log_fn.call(Lang.t("Ingen i gruppen er faldet."))
				return
	_queue({"kind": "spell", "spell": sid, "target": t})
	log_fn.call(Lang.t("%s gør klar til %s.") % [Game.party[int(e["m"])]["name"], DB.SPELLS[sid]["name"]])


func _queue_defend() -> void:
	_queue({"kind": "defend"})


func _cancel_order(i: int) -> void:
	if orders.has(i):
		var a: Dictionary = orders[i]
		if String(a["kind"]) == "potion":
			Game.bag.append(String(a["item"]))
		orders.erase(i)


func _queue(action: Dictionary) -> void:
	if actor < 0:
		return
	_cancel_order(actor)
	action["actor"] = actor
	orders[actor] = action
	_show_actions()


# --- Execution ------------------------------------------------------------

func _resolve_round(skip_party: bool) -> void:
	round_no += 1
	defending.clear()

	if not skip_party:
		for i in Game.party.size():
			var c: Dictionary = Game.party[i]
			if not c["alive"]:
				continue
			if _alive_monsters().is_empty():
				break
			if Game.is_paralyzed(c):
				orders.erase(i)
				continue
			if opening.has(i):
				opening[i] = int(opening[i]) - 1
				if int(opening[i]) <= 0:
					opening.erase(i)
					if open_fn.is_valid():
						open_fn.call(c)
				continue
			if not orders.has(i):
				# Put in defence only because there was no weapon, and has one now: strikes again.
				if _no_weapon.has(i) and mode_of(i) == "defend" and _armed(c):
					_no_weapon.erase(i)
					modes[i] = "fight"
				if mode_of(i) == "defend":
					defending[i] = true
					continue
				if mode_of(i) != "fight":
					continue
			var a: Dictionary = orders.get(i, {"kind": "attack", "target": -1})
			# A spell is a standing order and is cast again every round until the player gives
			# a new order or the magic runs out (MONSMOD.BAS:310-317, OpenDejenol Combat.cs:1050).
			if String(a.get("kind", "")) != "spell":
				orders.erase(i)
			if String(a["kind"]) == "attack" or (String(a["kind"]) == "spell"
					and String(DB.SPELLS[a["spell"]]["type"]) in ["dmg_one", "dmg_all", "banish"]):
				_provoke()
			match String(a["kind"]):
				"attack":
					_do_attack(c, int(a["target"]))
				"spell":
					if not _do_spell(c, String(a["spell"]), int(a["target"])):
						orders.erase(i)
						# A refused cast (out of magic, anti-magic) turns the order into Fight, as in
						# originalen (mdrcharCastSpell: sub102F pv01A6, mc01CE; Combat.RoundCheckCast).
						if _refused:
							modes[i] = "fight"
							_update_fighting()
				"potion":
					_do_potion(c, String(a["item"]), int(a["target"]))
				"item":
					_do_item(i, c, a)
				"defend":
					defending[i] = true
					log_fn.call(Lang.t("%s står i forsvar.") % c["name"])
	view.queue_redraw()
	if _alive_monsters().is_empty():
		_victory()
		return
	# The companions attack every round after the characters (monCompanionAttack), also when the owner
	# is set to None/Defend - when the monsters have attacked, or the party is fighting.
	if fighting or hostile:
		_companions_turn()
	view.queue_redraw()
	if _alive_monsters().is_empty():
		_victory()
		return
	# Friendly monsters sooner or later lose their patience (high CHA delays it).
	# Two-second rolls per round against EngageChance (the front monster's alignment).
	var lead_c := Game.active_char()
	var engage := false
	if not hostile and lead_c.has("name"):
		var ma := int(monsters[_alive_monsters()[0]].get("align", 1)) if not _alive_monsters().is_empty() else 1
		if join_offer.is_empty() and float(Game.rng.randi_range(1, 100)) < Game.engage_chance(ma, lead_c):
			engage = true
	if not hostile and engage:
		log_fn.call(Lang.t("[color=#b00000]Monstrene mister tålmodigheden og angriber![/color]"))
		hostile = true
		_apply_defaults()
		_show_actions()
	if hostile:
		join_offer = []
		_monsters_turn()
	else:
		pass
	if Game.party_dead():
		log_fn.call(Lang.t("[color=#c00000]Hele gruppen er faldet...[/color]"))
		_end("dead")
		return
	# The dead leave the party; the body stays behind (can be picked up with P).
	var before := _modes_by_name()
	var orders_before := _orders_by_name()
	var fallen := Game.drop_dead()
	if not fallen.is_empty():
		opening.clear()
		# The dead leave the party so the others move up: keep each survivor's order
		# (before, all orders were deleted, and the rest of the party just stood there taking hits).
		# A standing spell also follows its character, like in the original (the order belongs to
		# the character, not to the place in the party).
		_restore_orders(orders_before)
		_restore_modes(before)
		log_fn.call(Lang.t("[color=#c00000]%s er død. Liget ligger her.[/color]") % ", ".join(fallen))
	refresh_fn.call()
	if Game.party_dead():
		log_fn.call(Lang.t("[color=#c00000]Hele gruppen er faldet...[/color]"))
		_end("dead")
		return
	_refresh_view()
	if not menu_open:
		_show_actions()


func accept_join() -> void:
	if not visible or join_offer.is_empty():
		return
	var free := Game.MAX_COMPANIONS - Game.companions.size()
	var names := []
	for i in join_offer:
		if free <= 0:
			break
		var m: Dictionary = monsters[int(i)]
		if not m["alive"]:
			continue
		var comp := Game.make_companion(m, Game.FREE_WILL, Game.creature_id_level(Game.active_char(), m))
		comp["free"] = true  # joined of their own free will
		Game.companions.append(comp)
		m["alive"] = false
		m["joined"] = true  # vanishes from the screen instead of dropping dead
		free -= 1
		names.append(String(m["name"]))
	var grps := {}
	for i in join_offer:
		grps[int(monsters[int(i)].get("grp", 0))] = true
	join_offer = []
	if not names.is_empty():
		Sound.monster_cry(monsters[0], is_boss)
		log_fn.call(Lang.t("[color=#006000]%s følger nu med jer som ledsager.[/color]") % ", ".join(names))
		var left := 0
		for x in monsters:
			if x["alive"] and grps.has(int(x.get("grp", 0))):
				left += 1
		if left > 0:
			log_fn.call(Lang.t("[color=#006000]De andre (%d) bliver tilbage.[/color]") % left)
	refresh_fn.call()
	if _alive_monsters().is_empty():
		_end("flee")
		return
	_refresh_view()
	_show_actions()


func _provoke() -> void:
	join_offer = []
	if not hostile:
		hostile = true
		_apply_defaults()
		_refresh_view()
		log_fn.call(Lang.t("[color=#b00000]Monstrene bliver aggressive![/color]"))


func _retarget(t: int) -> int:
	var front := _front()
	if front.has(t):
		return t
	# The next in the group to be targeted; only when it is gone, the first one standing (MONSMOD.BAS:497-511).
	return int(front[0]) if not front.is_empty() else -1


func _hurt_monster(i: int, dmg: int, who: String, how: String, by: Dictionary = {}, companion: bool = false, kind: String = "weapon") -> void:
	var m: Dictionary = monsters[i]
	var before := int(m["hp"])
	m["hp"] = int(m["hp"]) - dmg
	var txt := Lang.t("%s %s %s for %d skade.") % [who, Lang.msg(how), _mn(m), dmg]
	if dmg > 0:
		monster_hurt.emit(int(m.get("grp", 0)), kind)
	# Experience to the one who hits (by how much damage) and the one who kills.
	var payer: Dictionary = by if not by.is_empty() else Game.active_char()
	if payer.has("name"):
		# Experience for every bit of damage that lands (sub0CDF via OpenDejenol).
		var gain := Game.exp_awarded(mini(dmg, maxi(0, before)), int(m.get("glvl", 1)), int(payer["level"]), companion)
		var pin := Game.give_xp(payer, gain)
		if pin != "":
			log_fn.call("[color=#806000]%s[/color]" % pin)
	if int(m["hp"]) <= 0:
		m["hp"] = 0
		m["alive"] = false
		Sound.monster_death(m)
		txt += Lang.t(" [color=#806000]%s dør![/color]") % _mn(m)
		status_lbl.text = Lang.t("I dræbte en!")
		if payer.has("name"):
			payer["kills"] = int(payer.get("kills", 0)) + 1
			if int(m["xp"]) > int(payer.get("deadliest_xp", 0)):
				payer["deadliest_xp"] = int(m["xp"])
				payer["deadliest"] = String(m["name"])
				payer["deadliest_day"] = Game.day
		for q in Game.quest_kill(m):
			log_fn.call("[color=#000080]%s[/color]" % q)
		for q in Tavern.on_kill(m, payer):
			log_fn.call("[color=#000080]%s[/color]" % q)
		# The thief's loot that it did not get away with.
		# The original (monGetGold): the recovered gold is put in the pot and shared by everyone when
		# the fight is won.
		var sg := int(m.get("stolen_gold", 0))
		if sg > 0:
			recovered += sg
			m["stolen_gold"] = 0
			txt += " %s Gold recovered!" % Game.fmt(sg)
	else:
		status_lbl.text = Lang.t("%s ramte for %d skade!") % [who, dmg]
	log_fn.call(txt)


## Does the character hold a weapon it can strike with?
func _armed(c: Dictionary) -> bool:
	var w := String(c.get("weapon", ""))
	return w != "" and DB.ITEMS.has(w) and Game.weapon_swings(c) + Game.extra_swings(c) >= 1


## As in the original: the weapon's swings plus the guild's extra swings, but a new swing
## only comes if the previous one killed its target.
func _do_attack(c: Dictionary, target: int) -> void:
	# The original (MODULE4.BAS:325-327): without a weapon you do not strike at all, but defend.
	var w0 := String(c.get("weapon", ""))
	if DB.mordor_loaded and (w0 == "" or not DB.ITEMS.has(w0)):
		log_fn.call("%s: Using no weapon!" % c["name"])
		var pi := Game.party.find(c)
		if pi >= 0:
			modes[pi] = "defend"
			_no_weapon[pi] = true
		return
	var swings := Game.weapon_swings(c) + Game.extra_swings(c)
	# A weapon with 0 swings and no extra swings gives nothing (MODULE4.BAS:325-327).
	if DB.mordor_loaded and swings < 1:
		log_fn.call("%s: Using no weapon!" % c["name"])
		var pz := Game.party.find(c)
		if pz >= 0:
			modes[pz] = "defend"
			_no_weapon[pz] = true
		return
	var t := target
	for n in swings:
		t = _retarget(t)
		if t < 0:
			return
		# Two ways a weapon does not work at all (MODULE4.BAS:347-363).
		var tm: Dictionary = monsters[t]
		var wid := String(c.get("weapon", ""))
		var wfloor := int(DB.ITEMS[wid].get("level", 0)) if wid != "" and DB.ITEMS.has(wid) else 0
		if Game.monster_has(tm, 4) and wfloor < int(int(tm.get("found", 1)) / 2):
			log_fn.call("%s: Weapon has no effect!" % c["name"])
			modes[Game.party.find(c)] = "defend"
			return
		if Game.monster_has(tm, 5):
			log_fn.call("%s: Weapon has no effect!" % c["name"])
			return
		_swing(c, t)
		if bool(monsters[t].get("alive", true)) and int(monsters[t]["hp"]) > 0:
			return


func _swing(c: Dictionary, t: int) -> void:
	var m: Dictionary = monsters[t]
	var glvl := int(m.get("glvl", 1))
	# Critical hit and backstab are rolled separately and can hit the same swing (MODULE4.BAS).
	var crit := float(int(Game.rng.randf() * 100)) < Game.crit_chance(c, glvl)
	var stab := float(int(Game.rng.randf() * 100)) < Game.backstab_chance(c, glvl)
	var dmg := Game.character_damage(c, m, crit, stab)
	if dmg <= 0:
		Sound.play("SWING")
		log_fn.call(Lang.t("%s rammer ikke %s.") % [c["name"], _mn(m)])
		return
	var how := Lang.t("rammer")
	if crit:
		how = Lang.t("[color=#806000]rammer kritisk[/color]")
	elif stab:
		how = Lang.t("[color=#806000]stikker i ryggen på[/color]")
	Sound.play("SLICE" if crit or stab else "HIT")
	_hurt_monster(t, dmg, c["name"], how, c)


## Returns false when the spell cannot be cast again (so the standing order is deleted).
## Set by _do_spell when the cast was refused (anti-magic or too little magic), as opposed to a
## spell that simply should not be repeated.
var _refused := false


func _do_spell(c: Dictionary, sid: String, target: int) -> bool:
	var sp: Dictionary = DB.SPELLS[sid]
	_refused = false
	# Anti-magic is decided at every cast by the square the party stands on right now (MAINMOD2.BAS:520-526),
	# also for a standing order and for an item (no charge is used).
	if Game.anti_magic:
		log_fn.call(Lang.t("Antimagisk område! Her kan der ikke kastes besværgelser."))
		_refused = true
		return false
	if int(c["mp"]) < Game.spell_cost(c, sp):
		log_fn.call(Lang.t("%s har ikke nok mana.") % c["name"])
		_refused = true
		return false
	c["mp"] = int(c["mp"]) - Game.spell_cost(c, sp)
	Sound.play(_spell_sound(sp))
	match String(sp["type"]):
		"dmg_one", "dmg_all":
			_cast_at_groups(c, sid, target)
		"heal_one":
			_heal(Game.party[target], Game.spell_amount(c, sid), c["name"] + Lang.t(" helbreder"))
		"heal_all":
			log_fn.call(Lang.t("%s kaster %s.") % [c["name"], sp["name"]])
			for m in Game.alive_members():
				_heal(m, Game.spell_amount(c, sid), Lang.t("Lyset helbreder"))
		"revive":
			var who: Dictionary = Game.party[target]
			if who["alive"]:
				log_fn.call(Lang.t("%s kaster %s, men %s lever allerede.") % [c["name"], sp["name"], who["name"]])
			else:
				# Same rules as outside combat: CON chance, complications and age.
				var low := String(sp["name"]).to_lower()
				var tier := 3 if low.contains("resurrect") else (2 if low.contains("flesh") else 1)
				var kind: String = ["dead", "dead", "flesh", "resurrect"][tier]
				var why := Game.raise_refusal(who, kind)
				if why != "":
					log_fn.call("%s: %s" % [c["name"], why])
				else:
					log_fn.call("%s: %s" % [c["name"], Game.resolve_raise(who, kind, Game.raise_chance(who, tier))])
		"banish", "charm":
			_cast_at_groups(c, sid, target)
		"cure_par":
			if Game.is_paralyzed(c):
				c["ail"].erase("para")
			log_fn.call(Lang.t("%s kaster %s.") % [c["name"], sp["name"]])
		"protect":
			# Protection on one target: Protection = the caster's spell level / 2 + 1 (MAINMOD2.BAS:1046);
			# in combat it gives Int(LN(p)² × 3) defense (MonsterAttack.cs:890).
			var who: Dictionary = Game.party[target] if target >= 0 and target < Game.party.size() else c
			who["ail"]["protect"] = Game.spell_level(c, sid) / 2 + 1
			log_fn.call(Lang.t("[color=#0000a0]%s kaster %s på %s (+%d forsvar).[/color]") % [
				c["name"], sp["name"], who["name"], int(Game.protect_bonus(who))])
	# As in the original all spells are repeated; only resurrection makes no sense to repeat.
	return String(sp["type"]) != "revive"


## Damage, banish and charm spells as in the original (mdrcharCastSpell, MAINMOD2.BAS:
## 1403-1601 via OpenDejenol): from the selected group and on through `ngroups` of the four
## group slots (empty slots cost a step). In each group at most `pergroup`
## monsters are hit from the front, one at a time, and the spell stops at the first one that survives.
## Effect 100 is all or nothing. Charm only takes what it would have killed.
func _cast_at_groups(c: Dictionary, sid: String, target: int) -> void:
	var sp: Dictionary = DB.SPELLS[sid]
	var charm := String(sp["type"]) == "charm"
	if charm and c.get("companions", []).size() >= Game.MAX_COMPANIONS:
		log_fn.call("\"%s\" - No room for more Companions!" % sp["name"])
		return
	var ng := maxi(1, int(sp.get("ngroups", 1)))
	var per := maxi(1, int(sp.get("pergroup", 1)))
	if not sp.has("ngroups"):
		# Without the original data: "dmg_all" hits the whole front group.
		per = 99 if String(sp["type"]) == "dmg_all" else 1
	_provoke()
	var slots := 4
	var g0 := int(monsters[target].get("grp", 0)) if target >= 0 and target < monsters.size() else -1
	if g0 < 0 or _alive_in(g0).is_empty():
		g0 = -1
		for g in slots:
			if not _alive_in(g).is_empty():
				g0 = g
				break
	if g0 < 0:
		return
	log_fn.call(Lang.t("%s kaster %s!") % [c["name"], sp["name"]])
	var g := g0
	var done := 0
	var stepped := 0
	var any := false
	while true:
		if g > slots - 1:
			g = 0
		if _alive_in(g).is_empty():
			var gave_up := false
			while true:
				stepped += 1
				g += 1
				if g > slots - 1:
					g = 0
				if stepped >= slots:
					gave_up = true
					break
				if not _alive_in(g).is_empty():
					break
			if gave_up:
				break
		var reach := mini(per, _alive_in(g).size())
		for k in reach:
			var list := _alive_in(g)
			if list.is_empty():
				break
			var t := int(list[0])
			var m: Dictionary = monsters[t]
			var dmg := _spell_hit(c, sid, m)
			if int(sp.get("effect", 0)) == 100 and int(m["hp"]) - dmg > 0:
				break
			if charm:
				if dmg < int(m["hp"]):
					break
				any = true
				m["alive"] = false
				m["joined"] = true  # vanishes from the screen instead of dropping dead
				var cc: Array = c.get("companions", [])
				if cc.size() >= Game.MAX_COMPANIONS:
					log_fn.call("You charmed one, but there is no room for it.")
					break
				var comp := Game.make_companion(m, int(sp["level"]), Game.creature_id_level(c, m))
				cc.append(comp)
				Sound.monster_cry(m)
				log_fn.call("[color=#006000]You charmed one: %s.[/color]" % Game.comp_name(comp))
				continue
			if dmg <= 0:
				break
			any = true
			_hurt_monster(t, dmg, Lang.t("Magien"), Lang.t("rammer"), c, false, "magic")
			if monsters[t]["alive"] and int(monsters[t]["hp"]) > 0:
				break
		if _alive_monsters().is_empty():
			break
		g += 1
		done += 1
		stepped += 1
		if done >= ng or stepped >= ng:
			break
	if not any:
		# The original: a spell that did nothing sets the character to Fight.
		log_fn.call("%s: \"%s\" Failed!" % [c["name"], sp["name"]])
		var pi := Game.party.find(c)
		if pi >= 0:
			modes[pi] = "fight"
	if charm:
		refresh_fn.call()
		view.queue_redraw()


## Living monsters in group `g`, front first.
func _alive_in(g: int) -> Array:
	var out := []
	for i in monsters.size():
		if int(monsters[i].get("grp", 0)) == g and monsters[i]["alive"] and int(monsters[i]["hp"]) > 0:
			out.append(i)
	return out


## Spell Damage Formula with the monster's resistance.
func _spell_hit(c: Dictionary, sid: String, m: Dictionary) -> int:
	var sp: Dictionary = DB.SPELLS[sid]
	# Immune to all magic (bit 2), and charm does not work on charm-resistant ones (bit 3).
	if Game.monster_has(m, 2):
		return 0
	if int(sp.get("mclass", -1)) == 7 and Game.monster_has(m, 3):
		return 0
	# Only one monster class (Effect 75-99): banish, charm and for example Dispel Undead.
	var eff := int(sp.get("effect", 0))
	var only := eff - 75 if eff >= 75 and eff <= 99 else int(sp.get("mtype", -1))
	if only >= 0 and Game.monster_class_group(m) != only:
		return 0
	var amt := Game.spell_amount(c, sid)
	return maxi(0, roundi(amt * (1.0 - Game.spell_resist(sp, m) / 100.0)))


func _spell_sound(sp: Dictionary) -> String:
	var t := String(sp.get("type", ""))
	if t == "revive":
		return "RAISE"
	if t.begins_with("heal") or t == "protect":
		return "MAGIC2"
	var low := String(sp["name"]).to_lower()
	var cls := int(sp.get("mclass", -1))
	if cls == 0 or low.contains("ild") or low.contains("fire") or low.contains("flame"):
		return "FIRE"
	if cls == 1 or low.contains("cold") or low.contains("ice"):
		return "COLD"
	if cls == 2 or low.contains("lyn") or low.contains("lightning") or low.contains("shock"):
		return "SHOCK"
	return "MAGIC"


func _do_potion(c: Dictionary, id: String, target: int) -> void:
	var who: Dictionary = Game.party[target]
	if not who["alive"]:
		Game.bag.append(id)
		return
	var it: Dictionary = DB.ITEMS[id]
	if it["type"] == "potion":
		_heal(who, Game.roll_arr(it["heal"]), c["name"] + Lang.t(" giver en eliksir og helbreder"))
	else:
		var amt := Game.roll_arr(it["mana"])
		who["mp"] = mini(Game.max_mp_total(who), int(who["mp"]) + amt)
		log_fn.call(Lang.t("%s får %d mana.") % [who["name"], amt])


func _heal(who: Dictionary, amt: int, txt: String) -> void:
	if not who["alive"]:
		return
	var before := int(who["hp"])
	who["hp"] = mini(int(who["max_hp"]), before + amt)
	log_fn.call(Lang.t("[color=#006000]%s %s (+%d liv).[/color]") % [txt, who["name"], int(who["hp"]) - before])


## Bound companions from Confinement strike too.
## Use an item in combat: the item's spell without spell points, or its special effect.
func _do_item(i: int, c: Dictionary, a: Dictionary) -> void:
	var iid := String(a["item"])
	var slot := String(a.get("slot", ""))
	var k := int(a.get("k", -1))
	if Game.item_use_problem(c, iid, slot, k) != "":
		return
	var sid := String(a.get("spell", ""))
	if sid == "":
		log_fn.call(Game.use_special(c, iid, slot, k))
		return
	# If the party now stands on an anti-magic square, the item is refused and the order becomes Fight, as for
	# a spell (Combat.RoundCheckCast). No charge is used.
	if Game.anti_magic:
		log_fn.call(Lang.t("Antimagisk område! Her kan der ikke kastes besværgelser."))
		modes[i] = "fight"
		_update_fighting()
		return
	var e2 := {"m": i, "id": sid, "item": iid, "slot": slot, "k": k, "lvl": Game.item_cast_level(c, iid)}
	log_fn.call(Lang.t("%s bruger %s.") % [c["name"], DB.ITEMS[iid]["name"]])
	var extra := Game.item_cast(e2, func():
		_do_spell(c, sid, int(a["target"]))
		return "")
	if extra.strip_edges() != "":
		log_fn.call(extra.strip_edges())


## The companions' binding slips; one that turns on you becomes a new hostile group.
func _drift_companions(owner: Dictionary = {}) -> void:
	var res := Game.companion_drift(monsters, owner)
	for line in res["msgs"]:
		log_fn.call(line)
	add_foes(res["turned"])


## A companion has turned on you: it becomes a new hostile group.
func add_foes(turned: Array) -> void:
	if turned.is_empty():
		return
	for foe in turned:
		foe["grp"] = _free_slot()
		monsters.append(foe)
	hostile = true
	join_offer = []
	_apply_defaults()
	view.set("monsters", monsters)
	refresh_fn.call()
	_refresh_view()
	if not menu_open:
		_show_actions()


## The first of the four group places without living monsters. Spells only reach these four, so a
## new group takes over the place of a dead one; the dead are moved out of the way.
func _free_slot() -> int:
	var g := 0
	while g < Game.MAX_FOE_GROUPS - 1 and not _alive_in(g).is_empty():
		g += 1
	var spare := Game.MAX_FOE_GROUPS
	for m in monsters:
		spare = maxi(spare, int(m.get("grp", 0)) + 1)
	for m in monsters:
		if int(m.get("grp", 0)) == g and not m["alive"]:
			m["grp"] = spare
	if target_grp == g:
		target_grp = -1
	return g


## monCompanionAttack (MONSMOD.BAS:806-1359 via OpenDejenol Combat.CompanionTurn): each living
## companion in slots 1-4: breath, then the mishap roll, then spit, then the strike with stoning and electricity.
## A mishap hits someone else in the party (or their companion) instead of the monsters.
func _companions_turn() -> void:
	for owner in Game.party.duplicate():
		if not owner["alive"]:
			continue
		if _alive_monsters().is_empty():
			return
		if not _companion_round(owner):
			return


## One owner's companions. false = a character died (the original's Exit Sub).
func _companion_round(owner: Dictionary) -> bool:
	var owned := Game.party.find(owner)
	var st := {"breathed": false, "kills": 0, "suffix": ""}
	var comps: Array = owner.get("companions", [])
	for at in mini(4, comps.size()):
		if at >= comps.size():
			break
		var comp: Dictionary = comps[at]
		if int(comp["hp"]) <= 0:
			continue
		if _alive_monsters().is_empty():
			return true
		var af := int(comp.get("aflags", 0))
		var cg := int(comp.get("glvl", 1))
		if af & (1 << 3) or (af & (1 << 4) and not bool(st["breathed"])):
			if not _comp_breath(owner, comp, st, owned):
				return false
		var victim := _comp_mishap(1.0, 0.5, 20.0, cg, owned)
		var slot := _comp_spit_slot(owner) if victim >= 0 else -1
		if af & (1 << 5):
			if not _comp_spit(owner, comp, st, victim, slot):
				return false
		if _alive_monsters().is_empty():
			return true
		# The spell (MONSMOD.BAS:1038-1083): one per owner and round; the one who casts does not strike.
		var cast := false
		if int(comp.get("sflags", 0)) > 0 and not bool(st.get("cast", false)) and not Game.anti_magic:
			var sid := Game.choose_monster_spell(comp)
			if sid != "":
				cast = true
				st["cast"] = true
				if not _comp_cast(owner, comp, at, sid, owned):
					return false
		if not cast and not _comp_strike(owner, comp, st, victim, slot):
			return false
		if _alive_monsters().is_empty():
			return true
	return true


## CompanionCasts: a mishap (1.5 / 1 / 40) hits another party member and their first companions;
## otherwise the spell is cast at the monsters as damage, even a heal, which then does nothing.
func _comp_cast(owner: Dictionary, comp: Dictionary, at: int, sid: String, owned: int) -> bool:
	var sp: Dictionary = DB.SPELLS[sid]
	Sound.play(_spell_sound(sp))
	var ft := _comp_front()
	var facing: Dictionary = monsters[ft] if ft >= 0 else {}
	var v := _comp_mishap(1.5, 1.0, 40.0, int(comp.get("glvl", 1)), owned)
	if v >= 0 and v < Game.party.size():
		var hurt: Dictionary = Game.party[v]
		var dmg := Game.companion_spell_hits(sid, comp, hurt, "char", facing)
		if dmg > 0:
			log_fn.call("[color=#b00000]%s: You were accidently damaged for %d![/color]" % [hurt["name"], dmg])
			if not _comp_hurt_char(hurt, dmg, "a spell from a companion"):
				return false
		var suffix := ""
		var mine_list: Array = hurt.get("companions", [])
		for i in mini(int(sp.get("pergroup", 0)) + 1, 4):
			suffix = ""
			if i >= mine_list.size():
				continue
			var mine: Dictionary = mine_list[i]
			if int(mine["hp"]) <= 0:
				continue
			suffix = " and %s companions" % ("her" if String(hurt.get("gender", "m")) == "f" else "his")
			mine["hp"] = int(mine["hp"]) - Game.companion_spell_hits(sid, comp, mine, "comp", facing)
			if int(mine["hp"]) < 1:
				Sound.monster_death(mine)
				_comp_fell(hurt, mine)
		log_fn.call("%s cast \"%s\" on \"%s\"%s!" % [_comp_acc(owner, comp), sp["name"], hurt["name"], suffix])
		return true
	var prefix := "Comp. #%d " % (at + 1)
	log_fn.call(Lang.t("%s kaster %s.") % [Game.comp_name(comp), sp["name"]])
	var charm := String(sp.get("type", "")) == "charm"
	var ng := maxi(1, int(sp.get("ngroups", 1)))
	var per := int(sp.get("pergroup", 0))
	var groups := _groups()
	var g0 := -1
	for gi in groups.size():
		if not _alive_in(int(groups[gi][0])).is_empty():
			g0 = gi
			break
	var any := false
	if g0 >= 0 and per > 0:
		var gi := g0
		var done := 0
		while done < ng and gi < groups.size():
			var grp := int(groups[gi][0])
			var reach := mini(per, _alive_in(grp).size())
			for k in reach:
				var list := _alive_in(grp)
				if list.is_empty():
					break
				var t := int(list[0])
				var m: Dictionary = monsters[t]
				var dmg := Game.companion_spell_hits(sid, comp, m, "monster", facing)
				if int(sp.get("effect", 0)) == 100 and int(m["hp"]) - dmg > 0:
					break
				if charm:
					# A companion that charms gets nothing: the creature just disappears.
					if dmg < int(m["hp"]):
						break
					m["alive"] = false
					m["hp"] = 0
					any = true
					log_fn.call("%scharmed one!" % prefix)
					continue
				if dmg <= 0:
					break
				any = true
				_hurt_monster(t, dmg, Game.comp_name(comp), Lang.t("rammer"), owner, true, "magic")
				if monsters[t]["alive"] and int(monsters[t]["hp"]) > 0:
					break
			if _alive_monsters().is_empty():
				break
			gi += 1
			done += 1
	if not any:
		log_fn.call("%sfailed in casting \"%s\"!" % [prefix, sp["name"]])
	return true


func _comp_acc(owner: Dictionary, comp: Dictionary) -> String:
	return "%s: %s accidently" % [owner["name"], Game.comp_name(comp)]


## CompanionMishap.Victim: the chance (999 / level) × (bodies / 20) × factor, within the limits;
## then a party member is drawn; the owner themselves means no mishap.
func _comp_mishap(factor: float, low: float, high: float, cg: int, owned: int) -> int:
	if Game.party.is_empty():
		return -1
	var bodies := 0
	for c in Game.party:
		bodies += 1
		for cp in c.get("companions", []).slice(0, 4):
			if int(cp["hp"]) > 0:
				bodies += 1
	var lvl := float(cg) if cg > 0 else 1.0
	var ch := clampf((999.0 / lvl) * (bodies / 20.0) * factor, low, high)
	if not (Game.rng.randf() * 100.0 < ch):
		return -1
	var last := Game.party.size() - 1
	var drawn := Game.round_even(Game.rng.randf() * last) + 1
	return -1 if drawn == owned + 1 else drawn - 1


## CompanionSpit.Slot: one of the victim's own living companions, or the character themselves.
func _comp_spit_slot(of: Dictionary) -> int:
	var comps: Array = of.get("companions", [])
	var n := 0
	for k in mini(4, comps.size()):
		if int(comps[k]["hp"]) > 0:
			n += 1
	if n == 0 or not (Game.rng.randf() * 100.0 < n / float(n + 1) * 100.0):
		return -1
	for guard in 1000:
		var k := int(floorf(Game.rng.randf() * 4))
		if k < comps.size() and int(comps[k]["hp"]) > 0:
			return k
	return -1


func _comp_hurt_char(hurt: Dictionary, dmg: int, cause: String) -> bool:
	hurt["hp"] = int(hurt["hp"]) - dmg
	if int(hurt["hp"]) < 1:
		hurt["killed_by"] = cause
		_char_died(hurt)
		return false
	return true


func _comp_fell(hurt: Dictionary, comp: Dictionary) -> void:
	comp["hp"] = 0
	for line in Game.companions_fall(hurt):
		log_fn.call(line)


func _comp_front() -> int:
	for i in _front():
		if monsters[int(i)]["alive"]:
			return int(i)
	return -1


## Breath (MONSMOD.BAS:875-959): 50 %, 80 % against stronger and 20 % against weaker monsters.
func _comp_breath(owner: Dictionary, comp: Dictionary, st: Dictionary, owned: int) -> bool:
	var cg := int(comp.get("glvl", 1))
	var alive := _alive_monsters()
	if alive.is_empty():
		return true
	var lead_l := int(monsters[int(alive[0])].get("glvl", 1))
	var chance := 50
	if lead_l > cg + cg / 4.0:
		chance = 80
	if lead_l < cg - cg / 4.0:
		chance = 20
	if not (floorf(Game.rng.randf() * 100) < chance):
		return true
	var fire := (int(comp.get("aflags", 0)) & (1 << 3)) != 0
	var ri := 0 if fire else 1
	var v := _comp_mishap(2.0, 2.0, 40.0, cg, owned)
	if v >= 0 and v < Game.party.size():
		var hurt: Dictionary = Game.party[v]
		var dmg := Game.special_after_res(Game.special_raw(true, cg, Game.highest_guild_level(hurt)), Game.resist_of(hurt, ri))
		if dmg > 0:
			Sound.play("FIRE")
			log_fn.call("[color=#b00000]%s: You were accidently Breathed on for %d![/color]" % [hurt["name"], dmg])
			if not _comp_hurt_char(hurt, dmg, "the breath of a companion"):
				return false
		st["suffix"] = ""
		for mine in hurt.get("companions", []).slice(0, 4):
			if int(mine["hp"]) <= 0:
				continue
			st["suffix"] = " and %s companions" % ("her" if String(hurt.get("gender", "m")) == "f" else "his")
			mine["hp"] = int(mine["hp"]) - Game.special_after_res(Game.special_raw(true, cg, int(mine.get("glvl", 1))), Game._comp_res(mine, ri))
			if int(mine["hp"]) < 0:
				Sound.monster_death(mine)
				_comp_fell(hurt, mine)
		if int(st["kills"]) > 0:
			st["breathed"] = true
		log_fn.call("%s breathed on \"%s\"%s!" % [_comp_acc(owner, comp), hurt["name"], st["suffix"]])
		return true
	# No mishap: each group, front first; a kill brings the next one forward (at most 5).
	for g in _groups():
		st["kills"] = 0
		var idx: Array = g[1]
		while true:
			var front := -1
			for i in idx:
				if monsters[int(i)]["alive"]:
					front = int(i)
					break
			if front < 0:
				break
			var m: Dictionary = monsters[front]
			var dmg := Game.special_after_res(Game.special_raw(true, cg, int(m.get("glvl", 1))), Game._comp_res(m, ri))
			if dmg > 0:
				Sound.play("FIRE")
			_hurt_monster(front, maxi(0, dmg), Game.comp_name(comp), "breathes on", owner, true, "magic")
			if monsters[front]["alive"]:
				break
			st["kills"] = int(st["kills"]) + 1
			if int(st["kills"]) > 4:
				break
	if int(st["kills"]) > 0:
		st["breathed"] = true
	return true


## Acid spit (MONSMOD.BAS:968-1027): on a mishap at the victim or one of their companions,
## otherwise at the front one in the group being fought.
func _comp_spit(owner: Dictionary, comp: Dictionary, st: Dictionary, victim: int, slot: int) -> bool:
	var cg := int(comp.get("glvl", 1))
	if victim >= 0:
		var hurt: Dictionary = Game.party[victim]
		if slot < 0:
			var dmg := Game.special_after_res(Game.special_raw(false, cg, Game.highest_guild_level(hurt)), Game.resist_of(hurt, 10))
			if dmg <= 0:
				return true
			log_fn.call("%s spit on \"%s\"%s!" % [_comp_acc(owner, comp), hurt["name"], st["suffix"]])
			Sound.play("SPIT")
			log_fn.call("[color=#b00000]%s: You were accidently Spit on for %d![/color]" % [hurt["name"], dmg])
			return _comp_hurt_char(hurt, dmg, "the acid of a companion")
		var hc: Array = hurt.get("companions", [])
		if slot >= hc.size():
			return true
		var poor: Dictionary = hc[slot]
		var sp := Game.special_after_res(Game.special_raw(false, cg, int(poor.get("glvl", 1))), Game._comp_res(poor, 10))
		if sp <= 0:
			return true
		log_fn.call("%s spit on %s belonging to \"%s\"!" % [_comp_acc(owner, comp), Game.comp_name(poor), hurt["name"]])
		poor["hp"] = int(poor["hp"]) - sp
		if int(poor["hp"]) < 0:
			Sound.monster_death(poor)
			_comp_fell(hurt, poor)
		return true
	var f := _comp_front()
	if f < 0:
		return true
	var m: Dictionary = monsters[f]
	var hit := Game.special_after_res(Game.special_raw(false, cg, int(m.get("glvl", 1))), Game._comp_res(m, 10))
	if hit > 0:
		Sound.play("SPIT")
	_hurt_monster(f, maxi(0, hit), Game.comp_name(comp), "spits on", owner, true)
	return true


## The strike (MONSMOD.BAS:1085-1319), at the monsters, or on a mishap at the victim/their companion,
## with stoning (bit 8) and electricity (bit 6) afterwards.
func _comp_strike(owner: Dictionary, comp: Dictionary, st: Dictionary, victim: int, slot: int) -> bool:
	var f := _comp_front()
	if f < 0:
		return true
	var hurt: Dictionary = Game.party[victim] if victim >= 0 else {}
	var poor: Dictionary = {}
	if not hurt.is_empty() and slot >= 0:
		var hc: Array = hurt.get("companions", [])
		if slot >= hc.size() or int(hc[slot]["hp"]) <= 0:
			return true
		poor = hc[slot]
	var m: Dictionary = monsters[f]
	var af := int(comp.get("aflags", 0))
	var cg := int(comp.get("glvl", 1))
	var t_def: int
	var t_lvl: int
	var unseen: bool
	if hurt.is_empty():
		t_def = int(m.get("mdef", 0))
		t_lvl = int(m.get("glvl", 1))
		unseen = Game.monster_invisible(m)
	elif poor.is_empty():
		t_def = Game.char_def(hurt) + shield + (int(Game.protect_bonus(hurt)) if Game.has_state(hurt, "protect") else 0)
		t_lvl = Game.highest_guild_level(hurt)
		unseen = Game.is_invisible(hurt)
	else:
		t_def = int(poor.get("mdef", 0))
		t_lvl = int(poor.get("glvl", 1))
		unseen = Game.monster_invisible(poor)
	var dm := float(comp.get("dammod", 1.0))
	if af & (1 << 10) and Game.rng.randi_range(1, 100) <= Game.monster_crit_chance(cg, int(comp.get("found", 1)), t_lvl, false):
		dm += 4.0
	if af & (1 << 11) and Game.rng.randi_range(1, 100) <= Game.monster_crit_chance(cg, int(comp.get("found", 1)), t_lvl, true):
		dm += 1.0
	if unseen and not Game.monster_sees_invisible(comp):
		dm -= dm / 2.0
	var dmg := Game.fn0dee(int(comp.get("matk", 10)), t_def, cg, int(comp.get("str", 10)), dm)
	if dmg < 1:
		if hurt.is_empty():
			log_fn.call(Lang.t("%s rammer ikke %s.") % [Game.comp_name(comp), _mn(m)])
		return true
	if hurt.is_empty():
		# The experience goes to the owner (Combat.cs:1455).
		_hurt_monster(f, dmg, Game.comp_name(comp), Lang.t("bider"), owner, true, "claw")
	elif poor.is_empty():
		log_fn.call("[color=#b00000]%s: You were accidently hit for %d![/color]" % [hurt["name"], dmg])
		if not _comp_hurt_char(hurt, dmg, "a companion's blow"):
			return false
		log_fn.call("%s hit \"%s\"%s!" % [_comp_acc(owner, comp), hurt["name"], st["suffix"]])
	else:
		poor["hp"] = int(poor["hp"]) - dmg
		log_fn.call("%s hit %s belonging to \"%s\"!" % [_comp_acc(owner, comp), Game.comp_name(poor), hurt["name"]])
		if int(poor["hp"]) < 0:
			Sound.monster_death(poor)
			_comp_fell(hurt, poor)
			return true
	# The follow-up requires the group to still be standing.
	var mon := -1
	if hurt.is_empty():
		mon = _comp_front()
		if mon < 0:
			return true
	elif _comp_front() < 0:
		return true
	if af & (1 << 8):
		var res := Game._comp_res(monsters[mon], 7) if mon >= 0 else (Game.resist_of(hurt, 7) if poor.is_empty() else Game._comp_res(poor, 7))
		if Game.rng.randi_range(1, 100) > res:
			# Against a monster the original uses the companion's own Constitution. With "Fix: Companion
			# Stoning" it is the monster's, as for a character and another companion.
			var mon_con := int(monsters[mon].get("con", 10)) if mon >= 0 and Display.fix_comp_stone else int(comp.get("con", 10))
			var con := mon_con if mon >= 0 else (Game.stat(hurt, "con") if poor.is_empty() else int(poor.get("con", 10)))
			var ch := float(con) * (log(float(maxi(1, con))) / log(2.5)) - int(comp.get("found", 1))
			ch = minf(ch, 95.0)
			if Game.rng.randf() * 100.0 > ch:
				Sound.play("STONE")
				if mon >= 0:
					log_fn.call("%s Stoned one!" % Game.comp_name(comp))
					_hurt_monster(mon, int(monsters[mon]["hp"]), Game.comp_name(comp), "stones", owner, true)
					mon = _comp_front()
					if mon < 0:
						return true
				elif poor.is_empty():
					log_fn.call("%s stoned \"%s\"%s!" % [_comp_acc(owner, comp), hurt["name"], st["suffix"]])
					hurt["stoned"] = true
					hurt["killed_by"] = "being turned to stone by a companion"
					_char_died(hurt)
					return false
				else:
					log_fn.call("%s stoned %s belonging to \"%s\"!" % [_comp_acc(owner, comp), Game.comp_name(poor), hurt["name"]])
					Sound.monster_death(poor)
					poor["hp"] = 0
					hurt["companions"].erase(poor)
					for line in Game.companions_fall(hurt):
						log_fn.call(line)
					return true
	if af & (1 << 6):
		var lvl := int(monsters[mon].get("glvl", 1)) if mon >= 0 else (Game.highest_guild_level(hurt) if poor.is_empty() else int(poor.get("glvl", 1)))
		var r := Game._comp_res(monsters[mon], 2) if mon >= 0 else (Game.resist_of(hurt, 2) if poor.is_empty() else Game._comp_res(poor, 2))
		var zap := Game.special_after_res(Game.special_raw(false, cg, lvl), r)
		if zap > 0:
			Sound.play("SHOCK")
		if mon >= 0:
			_hurt_monster(mon, maxi(0, zap), Game.comp_name(comp), "electrocutes", owner, true, "magic")
		elif poor.is_empty():
			log_fn.call("[color=#b00000]%s: You were accidently electrocuted for %d![/color]" % [hurt["name"], zap])
			if not _comp_hurt_char(hurt, maxi(0, zap), "a companion's shock"):
				return false
			log_fn.call("%s electrocuted \"%s\"%s!" % [_comp_acc(owner, comp), hurt["name"], st["suffix"]])
		else:
			poor["hp"] = int(poor["hp"]) - zap
			log_fn.call("%s electrocuted %s belonging to \"%s\"!" % [_comp_acc(owner, comp), Game.comp_name(poor), hurt["name"]])
			if int(poor["hp"]) < 0:
				Sound.monster_death(poor)
				_comp_fell(hurt, poor)
	return true


## The monsters' turn (MonsterAttacks): each group picks one character, weighted 100, 50, 25 … by
## place in the party, and attacks it with its whole attack. moving = you walk away from them: then each
## group only strikes with AttackChance (Dex against Dex).
func _monsters_turn(moving: bool = false) -> void:
	var members := Game.alive_members()
	if members.is_empty():
		return
	var total := 0.0
	var share := 100
	for i in members.size():
		total += share
		share /= 2
	for g in _groups():
		members = Game.alive_members()
		if members.is_empty():
			return
		var last := members.size() - 1
		var target := 0
		var roll := Game.rng.randi_range(1, 100)
		var acc := 100.0
		var step := 100.0
		var guard := 0
		while acc / total * 100.0 < roll and guard < 32:
			guard += 1
			target = mini(target + 1, last)
			step = floorf(step / 2.0)
			acc += step
		var c: Dictionary = members[mini(target, last)]
		var lead: Dictionary = monsters[int(g[1][0])]
		if moving and Game.rng.randi_range(1, 100) >= Game.attack_chance_moving(lead, c):
			continue
		_group_attack(c, g[1])
		_attacker = {}
		# sub0E85 (MONSMOD.BAS:3404-3409): the one attacked calls for help if badly wounded.
		var cry := Game.help_cry(c)
		if cry != "":
			log_fn.call(cry)


func _group_attack(c: Dictionary, idx: Array) -> void:
	var m: Dictionary = monsters[int(idx[0])]
	_attacker = m
	monster_acted.emit(int(m.get("grp", 0)))
	# The monster's attack sound by class (sub0D35).
	Sound.monster_cry(m, is_boss)
	var af := int(m.get("aflags", 0))
	var comps: Array = c.get("companions", [])
	# Breath (bit 3/4)
	if af & (1 << 3) or af & (1 << 4):
		var br := Game.monster_breath(m, c)
		if br != "":
			monster_landed.emit(int(m.get("grp", 0)))
			log_fn.call(br)
			if not c["alive"]:
				_char_died(c)
				return
	# Acid (bit 5)
	if af & (1 << 5):
		for line in Game.monster_acid(m, c):
			monster_landed.emit(int(m.get("grp", 0)))
			log_fn.call("[color=#b00000]%s[/color]" % line)
		if not c["alive"]:
			_char_died(c)
			return
	var attackers := mini(idx.size(), 5)
	var dealt := 0
	var hits_on_char := 0
	var any_hit := false
	var spell_hit_comp := false   # a spell hurt a companion (only for the figures)
	var char_targeted := false
	var cast := ""
	var crit := false
	var stab := false
	var hit_comps := []
	for n in attackers:
		var mm: Dictionary = monsters[int(idx[n])]
		var dm := float(mm.get("dammod", 1.0))
		if dm <= 0.0:
			dm = 1.0
		if int(mm.get("sflags", 0)) > 0 and not Game.anti_magic:
			var sid := Game.choose_monster_spell(mm)
			if sid != "":
				cast = sid
				# The original assigns ("dealt = ...", MONSMOD.BAS:2839), so the strikes from the monsters before
				# the spell are lost. With "Fix: Monster Spell Damage" they are added together.
				var spell_dmg := Game.monster_spell_hits(c, sid, mm, false)
				dealt = dealt + spell_dmg if Display.fix_mon_spell else spell_dmg
				char_targeted = true
				hits_on_char += 1
				Sound.play(_spell_sound(DB.SPELLS[sid]))
				# The spell also reaches the first AffectGroup + 1 companions (MonsterAttack.cs:401-424).
				var reach := int(DB.SPELLS[sid].get("pergroup", 0))
				for ci in mini(mini(reach + 1, 4), comps.size()):
					var comp: Dictionary = comps[ci]
					if int(comp["hp"]) > 0:
						var comp_dmg := Game.monster_spell_hits(comp, sid, mm, true)
						comp["hp"] = int(comp["hp"]) - comp_dmg
						if comp_dmg > 0:
							spell_hit_comp = true
				break
		# Against the character or one of their living companions.
		var alive_c := []
		for comp in comps:
			if int(comp["hp"]) > 0:
				alive_c.append(comp)
		var tcomp: Dictionary = {}
		if not alive_c.is_empty() and not (Game.rng.randi_range(1, 100) < 100.0 / (alive_c.size() + 1)):
			tcomp = alive_c[Game.rng.randi_range(0, alive_c.size() - 1)]
		# An invisible target is harder to hurt, unless the monster sees invisible (bit 0).
		if tcomp.is_empty():
			if Game.is_invisible(c) and not Game.monster_sees_invisible(mm):
				dm -= 0.5
		elif Game.monster_invisible(tcomp) and not Game.monster_sees_invisible(mm):
			dm -= 0.5
		# The one opening a chest is easier to hit (their companions too).
		if opening.has(Game.party.find(c)):
			dm += 0.75
		var tdef := 0
		if tcomp.is_empty():
			tdef = Game.char_def(c) + shield
			if Game.has_state(c, "protect"):
				tdef += int(Game.protect_bonus(c))
			char_targeted = true
		else:
			tdef = int(tcomp.get("mdef", 0))
		crit = false
		stab = false
		var glv := int(mm.get("glvl", 1))
		var tl := int(c["level"])
		if af & (1 << 10) and Game.rng.randi_range(1, 100) <= Game.monster_crit_chance(glv, int(mm.get("found", 1)), tl, false):
			dm += 2.0
			crit = true
		if af & (1 << 11) and Game.rng.randi_range(1, 100) <= Game.monster_crit_chance(glv, int(mm.get("found", 1)), tl, true):
			dm += 1.0
			stab = true
		var tsize := Game.race_size(c) if tcomp.is_empty() else int(tcomp.get("msize", 2))
		var msz := int(mm.get("msize", 2))
		if tsize < msz:
			dm += absi(tsize - msz) / 10.0
		elif tsize > msz:
			dm -= absi(tsize - msz) / 10.0
		var blow := Game.fn0dee(int(mm["matk"]), tdef, glv, int(mm.get("strraw", mm["str"])), dm)
		if blow > 0:
			any_hit = true
			if tcomp.is_empty():
				hits_on_char += 1
				dealt += blow
			else:
				tcomp["hp"] = int(tcomp["hp"]) - blow
				if not hit_comps.has(tcomp):
					hit_comps.append(tcomp)
	if dealt > 0 or any_hit or spell_hit_comp:
		monster_landed.emit(int(m.get("grp", 0)))
	# Fallen companions: the largest is carried along (to the Morgue), the rest are lost.
	for comp in comps:
		if int(comp["hp"]) <= 0 and not bool(comp.get("fell", false)):
			comp["fell"] = true
			comp["hp"] = 0
			log_fn.call(Lang.t(" [color=#c00000]%s dør.[/color]") % Game.comp_name(comp))
	for line in Game.companions_fall(c):
		log_fn.call(line)
	var caption := ""
	var da := Lang.lang() == "da"
	if dealt > 0:
		if cast != "":
			caption = (("Monstret kastede \"%s\" og gav %d skade!" if da else "Monster cast \"%s\" for %d damage!")
				% [DB.SPELLS[cast]["name"], dealt])
		elif da:
			var how := "ramte"
			if crit and stab:
				how = "gav et dødeligt hug"
			elif crit:
				how = "ramte kritisk"
			elif stab:
				how = "stak i ryggen og ramte"
			var who := Game.monster_plural(_mn(m)) if hits_on_char > 1 else _mn(m)
			caption = "%d %s %s for %d!" % [hits_on_char, who, how, dealt]
		else:
			caption = "%d %s" % [hits_on_char, _mn(m)]
			if crit and stab:
				caption += " delivered a Lethal"
			else:
				if crit:
					caption += " Critically"
				if stab:
					caption += " Backstabbed and"
			caption += " hit for %d!" % dealt
	elif cast != "":
		caption = ("Monstrets forsøg på at kaste \"%s\" mislykkedes!" if da else "Monster's attempt to cast \"%s\" failed!") % DB.SPELLS[cast]["name"]
	else:
		caption = Lang.msg("Monsters missed." if idx.size() > 1 else "Monster missed.")
	if char_targeted:
		if dealt > 0:
			if crit and stab:
				Sound.play("RIP")
			elif crit:
				Sound.play("CHIT")
			elif stab:
				Sound.play("BSTAB")
			Sound.play("OUCH")
			c["hp"] = int(c["hp"]) - dealt
		log_fn.call("[color=#b00000]%s: %s[/color]" % [c["name"], caption] if dealt > 0 else "%s: %s" % [c["name"], caption])
	if int(c["hp"]) <= 0:
		c["hp"] = 0
		c["alive"] = false
		c["killed_by"] = "a " + String(m["name"])
		_char_died(c)
		return
	# Electricity (bit 6) on every target that was hit.
	if af & (1 << 6):
		for line in Game.monster_electro(m, c, [dealt], hit_comps):
			log_fn.call("[color=#b00000]%s[/color]" % line)
		if not c["alive"]:
			_char_died(c)
			return
	if c["alive"]:
		var watched := Game.party.find(Game.active_char())
		for line in Game.monster_after_hit(m, c, dealt, any_hit, defending.has(watched)):
			log_fn.call("[color=#b00000]%s[/color]" % line)
		if not c["alive"]:
			_char_died(c)
		# A thief that ran off: the last one in the group disappears.
		if bool(m.get("thief_leaves", false)):
			m.erase("thief_leaves")
			Sound.play("BYE")
			# Say clearly that the loot is gone; otherwise you think you get it back by killing the group.
			var tg := int(m.get("thief_gold", 0))
			var ti := String(m.get("thief_item", ""))
			m.erase("thief_gold")
			m.erase("thief_item")
			var loot := ""
			if tg > 0 and ti != "":
				loot = "%s Gold and the %s" % [Game.fmt(tg), ti]
			elif tg > 0:
				loot = "%s Gold" % Game.fmt(tg)
			else:
				loot = "the %s" % ti
			log_fn.call("[color=#b00000]%s runs off with %s![/color]" % [_mn(m), loot])
			for j in range(idx.size() - 1, -1, -1):
				var gone: Dictionary = monsters[int(idx[j])]
				if gone["alive"]:
					gone["alive"] = false
					gone["gone"] = true
					break
			view.queue_redraw()
			_refresh_view()


func _char_died(c: Dictionary) -> void:
	Sound.play("DIE")
	if not _attacker.is_empty() and not is_boss:
		Game.lib_file_monster(_attacker, c, 0, true)
	c["hp"] = 0
	c["alive"] = false
	log_fn.call(Lang.t(" [color=#c00000]%s falder![/color]") % c["name"])
	if Tavern.enabled():
		Tavern.add_news("%s was killed on level %d of the dungeon." % [c["name"], Game.depth])


func _victory() -> void:
	var alive := Game.alive_members()
	var txt := "[color=#806000]Victory![/color]"
	Game.pending_chest = {}
	var here := Game.chest_at(Game.depth, Game.pos)
	if not here.is_empty():
		# "Hmm" (FOUND.WAV) only when the monsters left a container.
		Sound.play("FOUND")
		txt += Lang.t(" Monstrene efterlod en %s.") % Lang.t(Game.CONTAINER_DA[int(here["kind"])])
	else:
		# Without a container you just pick up the gold, shared equally.
		# Without a chest: the encounter's gold (class 0 gives half), as in the original.
		var gold := Game.encounter_gold(monsters, 0, false)
		# monGetGold: CLng(total / count) to everyone in the party, the dead too (GoldShare).
		if gold > 0 and not Game.party.is_empty():
			var gshare := Game.round_even(float(gold) / Game.party.size())
			for c in Game.party:
				c["gold"] = int(c["gold"]) + gshare
			txt += Lang.t(" [color=#0000c0]Jeres andel er %s guld![/color]") % Game.fmt(gshare)
	if recovered > 0 and not Game.party.is_empty():
		var rshare := Game.round_even(float(recovered) / Game.party.size())
		for c in Game.party:
			c["gold"] = int(c["gold"]) + rshare
		txt += " [color=#0000c0]You recovered %s Gold (%s each)![/color]" % [Game.fmt(recovered), Game.fmt(rshare)]
		recovered = 0
	log_fn.call(txt)
	for c in alive:
		if Game.can_train(c):
			log_fn.call(Lang.t("%s kan stige et niveau i sit laug.") % c["name"])
	refresh_fn.call()
	_end("boss" if is_boss else "win")


func _end(result: String) -> void:
	timer.stop()
	opening.clear()
	for i in orders.keys():
		_cancel_order(int(i))
	visible = false
	UI.clear(buttons)
	finished.emit(result)

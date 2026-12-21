extends SceneTree
## Controller-layoutet i dybet: bygges med UI.pad_ui, skifter med Pad.layout_pad (Auto), og
## en kamp/skærm bygges om uden fejl. Screenshots i /tmp/padlayout_*.png. Kræver ikke originalens data.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var UIs = load("res://scripts/ui.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var party := []
	for nm in ["Aldric", "Freya", "Gareth", "Rowan"]:
		var c: Dictionary = Gm.create_character(nm, DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
		party.append(c)
	Gm.party = party
	Gm.roster = {}
	for c in party:
		Gm.roster[c["name"]] = c
	Gm.depth = 1
	Dp.pad_layout = "auto"
	PadS.layout_pad = true
	Gm.goto("dungeon", {})
	await _wait(40)
	var d = main.current
	var ok := true
	if not UIs.pad_ui or d.pad_party == null or d.pad_party.get_child_count() != 4:
		print("FEJL: controller-layout ikke bygget")
		ok = false
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_dungeon.png")
	# Knapguiden: væk, mens gruppen går, frem igen efter lidt ro; "off" = aldrig, "always" = altid.
	Dp.pad_guide = "auto"
	d.moving = true
	await _wait(30)
	if d.pad_prompts.modulate.a > 0.05:
		print("FEJL: knapguiden toner ikke ud, mens man går (%.2f)" % d.pad_prompts.modulate.a)
		ok = false
	d.moving = false
	await create_timer(d.GUIDE_WAIT + 0.8).timeout
	if d.pad_prompts.modulate.a < 0.95:
		print("FEJL: knapguiden kommer ikke frem igen (%.2f)" % d.pad_prompts.modulate.a)
		ok = false
	Dp.pad_guide = "off"
	await create_timer(0.5).timeout
	if d.pad_prompts.modulate.a > 0.05:
		print("FEJL: knapguiden er ikke slået fra")
		ok = false
	Dp.pad_guide = "always"
	d.moving = true
	await create_timer(0.8).timeout
	if d.pad_prompts.modulate.a < 0.95:
		print("FEJL: knapguiden er ikke altid fremme")
		ok = false
	d.moving = false
	Dp.pad_guide = "auto"
	# Karakterark (L3), med et par ting i tasken.
	for id in DBn.ITEMS.keys().slice(0, 4):
		Gm.party[0]["bag"].append(String(id))
	d._pad_toggle_sheet()
	await _wait(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_sheet.png")
	if d.pad_sheet_ui == null or not d.pad_sheet_ui.visible:
		print("FEJL: controller-arket blev ikke vist")
		ok = false
	# A på en ting i tasken tager den på (Wear), som Use/Wear med musen.
	var nbag: int = Gm.party[0]["bag"].size()
	var ab := InputEventJoypadButton.new()
	ab.button_index = JOY_BUTTON_A
	ab.pressed = true
	Input.parse_input_event(ab)
	await _wait(4)
	if Gm.party[0]["bag"].size() != nbag - 1:
		print("FEJL: A tog ikke tingen på (%d -> %d)" % [nbag, Gm.party[0]["bag"].size()])
		ok = false
	# En tilstand (Poisoned) står i sit eget afsnit på Stats, ikke efter en evne.
	var ail: Dictionary = Gm.party[0].get("ail", {})
	ail["poison"] = 1
	Gm.party[0]["ail"] = ail
	var srows: Array = d.pad_sheet_ui._info_rows("stats", Gm.party[0])
	var glued := false
	var own := false
	for r in srows:
		if String(r.get("sub", "")).contains("Poison"):
			glued = true
		if String(r.get("text", "")).begins_with("Poison"):
			own = true
	if glued or not own:
		print("FEJL: tilstanden står ikke for sig selv på Stats")
		ok = false
	ail.erase("poison")
	for t in d.pad_sheet_ui.TABS.size():
		d.pad_sheet_ui.step_tab(1)
		await _wait(3)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_sheet_%d.png" % ((t + 1) % d.pad_sheet_ui.TABS.size()))
	if d.pad_sheet_ui.cur != "items":
		print("FEJL: fanerne går ikke rundt")
		ok = false
	d._pad_toggle_sheet()
	await _wait(3)
	# Spell-ikonerne (own_art/icons/spells) findes og kan hentes.
	var MPi = load("res://scripts/mordor_pics.gd")
	if MPi.spell_icon("s1") == null or MPi.spell_icon("s93_102") == null or not MPi.has_spell_icons():
		print("FEJL: spell-ikonerne mangler")
		ok = false
	# Buffer-hjulet: venstre pind skubbes (man går med D-pad'en).
	var PadA = load("res://scripts/pad.gd")
	PadA.active = true
	var pos0: Vector2i = Gm.pos
	var mx := InputEventJoypadMotion.new()
	mx.axis = JOY_AXIS_LEFT_X
	mx.axis_value = 1.0
	Input.parse_input_event(mx)
	await _wait(4)
	if d.wheel == null:
		print("FEJL: buffer-hjulet åbnede ikke med venstre pind")
		ok = false
	else:
		await _wait(3)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_wheel.png")
	var m0 := InputEventJoypadMotion.new()
	m0.axis = JOY_AXIS_LEFT_X
	m0.axis_value = 0.0
	Input.parse_input_event(m0)
	await _wait(4)
	if d.wheel != null:
		print("FEJL: buffer-hjulet lukkede ikke, da pinden blev sluppet")
		ok = false
	if Gm.pos != pos0 or d.moving:
		print("FEJL: venstre pind flyttede gruppen")
		ok = false
	# X: Cast/Use-menuen i controller-stil.
	var xb := InputEventJoypadButton.new()
	xb.button_index = JOY_BUTTON_X
	xb.pressed = true
	d._pad_event(xb)
	await _wait(6)
	var cm = d._overlay()
	if cm == null or not ("pad" in cm) or cm.pad == null:
		print("FEJL: X åbnede ikke Cast/Use i controller-stil")
		ok = false
	else:
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_cast.png")
		var bb := InputEventJoypadButton.new()
		bb.button_index = JOY_BUTTON_B
		bb.pressed = true
		Input.parse_input_event(bb)
		await _wait(4)
		if is_instance_valid(cm) and not cm.is_queued_for_deletion():
			print("FEJL: B lukker ikke Cast/Use")
			ok = false
	# R3: Join med controller (Rowan venter på samme felt, uden kode).
	var ro: Dictionary = Gm.party.pop_back()
	ro["loc"] = [Gm.depth, Gm.pos.x, Gm.pos.y]
	var r3 := InputEventJoypadButton.new()
	r3.button_index = JOY_BUTTON_RIGHT_STICK
	r3.pressed = true
	d._pad_event(r3)
	await _wait(8)
	var jl = d._overlay()
	if jl == null or not String(jl.get_script().resource_path).ends_with("pad_join.gd"):
		print("FEJL: R3 åbnede ikke Join")
		ok = false
	else:
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_join.png")
		var a2 := InputEventJoypadButton.new()
		a2.button_index = JOY_BUTTON_A
		a2.pressed = true
		Input.parse_input_event(a2)
		await _wait(8)
		if not Gm.in_party("Rowan") or (is_instance_valid(jl) and not jl.is_queued_for_deletion()):
			print("FEJL: A i Join tog ikke Rowan med")
			ok = false
	if not Gm.in_party("Rowan"):
		Gm.party.append(ro)
	# Y: saml et lig op, og Y igen lægger det fra (uden for kamp).
	var dead: Dictionary = Gm.create_character("Corwin", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	dead["alive"] = false
	dead["loc"] = [Gm.depth, Gm.pos.x, Gm.pos.y, 0]
	Gm.roster["Corwin"] = dead
	var yb := InputEventJoypadButton.new()
	yb.button_index = JOY_BUTTON_Y
	yb.pressed = true
	d._pad_event(yb)
	await _wait(3)
	if not Gm.is_carried("Corwin"):
		print("FEJL: Y samlede ikke liget op")
		ok = false
	d._pad_event(yb)
	await _wait(3)
	if Gm.is_carried("Corwin") or Gm.bodies_at(Gm.depth, Gm.pos).size() != 1:
		print("FEJL: Y lagde ikke liget fra")
		ok = false
	Gm.roster.erase("Corwin")
	# Skift af udseende bevarer retningen, også mod en væg.
	var LvS = load("res://scripts/levels.gd")
	var wall_dir := -1
	for k in 4:
		if not LvS.can_move(d.level, Gm.pos, k):
			wall_dir = k
	if wall_dir >= 0:
		Gm.facing = wall_dir
		d.relayout()
		await _wait(30)
		d = main.current
		if Gm.facing != wall_dir:
			print("FEJL: skift af udseende drejede gruppen (%d -> %d)" % [wall_dir, Gm.facing])
			ok = false
	# Det store kort med controller: VIEW åbner, LT zoomer, B lukker.
	var vb := InputEventJoypadButton.new()
	vb.button_index = JOY_BUTTON_BACK
	vb.pressed = true
	d._pad_event(vb)
	await _wait(6)
	if d.big_map == null:
		print("FEJL: VIEW åbnede ikke det store kort")
		ok = false
	else:
		var c0 := float(d.big_am.get("cell"))
		var lt := InputEventJoypadMotion.new()
		lt.axis = JOY_AXIS_TRIGGER_LEFT
		lt.axis_value = 1.0
		d._pad_event(lt)
		await _wait(3)
		if float(d.big_am.get("cell")) >= c0:
			print("FEJL: LT zoomer ikke ud på det store kort")
			ok = false
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_bigmap.png")
		lt.axis_value = 0.0
		d._pad_event(lt)
		var bb2 := InputEventJoypadButton.new()
		bb2.button_index = JOY_BUTTON_B
		bb2.pressed = true
		d._pad_event(bb2)
		await _wait(4)
		if d.big_map != null and is_instance_valid(d.big_map):
			print("FEJL: B lukker ikke det store kort")
			ok = false
	# Tilbage til mus: en tydelig musebevægelse skifter layoutet.
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(200, 0)
	PadS.note_input(mm)
	if PadS.layout_pad:
		print("FEJL: musen skiftede ikke tilbage")
		ok = false
	await _wait(90)
	d = main.current
	if UIs.pad_ui or d.pad_party != null:
		print("FEJL: dybet blev ikke bygget om til mus-layoutet")
		ok = false
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_mouse.png")
	# Et lille puf til musen skifter ikke.
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	PadS.note_input(jb)
	var small := InputEventMouseMotion.new()
	small.relative = Vector2(5, 0)
	PadS.note_input(small)
	if not PadS.layout_pad:
		print("FEJL: et lille musepuf skiftede layoutet")
		ok = false
	await _wait(90)
	d = main.current
	if not UIs.pad_ui:
		print("FEJL: ikke bygget om til controller")
		ok = false
	# Kamp i controller-layoutet, og et skift til mus midt i kampen: kampen fortsætter.
	var gs: Array = [[Gm.def_id(DBn.MONSTERS[1][0]), 3], [Gm.def_id(DBn.MONSTERS[1][1 % DBn.MONSTERS[1].size()]), 1]]
	var mons: Array = Gm.monsters_from_groups(gs)
	mons[0]["engaged"] = true
	for m in mons:
		m["hp"] = 99999
	for c in Gm.party:
		c["max_hp"] = 99999
		c["hp"] = 99999
	# En kiste på feltet giver hinten "A: åbn kisten"; når kampen starter, skal chippen væk,
	# ellers står en tom boks under monstrene.
	Gm.place_chest(Gm.depth, Gm.pos, {"kind": 1, "cls": 1, "trap": 2, "traps": 4, "guess": -1, "inspected": [], "locked": true, "gold": 50, "level": 1, "glvl": 1, "mdex": 10, "drops": [], "droplvl": 1, "itemch": 0, "box3": 0, "depth": 1, "from": "Orc"})
	d._update_labels()
	if not d.pad_hint.visible:
		print("FEJL: kistens hint blev ikke vist")
		ok = false
	# No mouse buttons at the chest; A casts Charm of Opening when it is locked and somebody can.
	d._show_chest()
	await _wait(2)
	if not d.chest_panel.visible or d.chest_btns.get_child_count() > 0:
		print("FEJL: the mouse buttons are shown at the chest")
		ok = false
	var can: bool = d._pad_can_unlock()
	if can != (d._pad_hint_text() == load("res://scripts/lang.gd").t("A: kast Åbningsformular")):
		print("FEJL: the hint at a locked chest is wrong")
		ok = false
	Gm.chest_at(Gm.depth, Gm.pos)["locked"] = false
	if d._pad_can_unlock() or d._pad_hint_text() != load("res://scripts/lang.gd").t("A: åbn kisten"):
		print("FEJL: an open chest has the wrong hint")
		ok = false
	await _wait(2)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_chest.png")
	d._start_combat(mons, false)
	await _wait(10)
	if d.pad_hint.visible:
		print("FEJL: tom hint-boks under monstrene i kamp")
		ok = false
	d.combat.set_mode(0, "fight")
	d.combat.set_mode(1, "defend")
	await _wait(10)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_combat.png")
	# No help line in the controller layout (the guide has the buttons), but with mouse and keyboard.
	d.combat._show_actions()
	if String(d.combat.prompt.text) != "":
		print("FEJL: help line in the controller layout: " + d.combat.prompt.text)
		ok = false
	var mref: Array = d.combat.monsters
	PadS.note_input(mm)
	await _wait(90)
	var d2 = main.current
	if d2 == d or not d2.in_combat or not is_same(d2.combat.monsters, mref) or UIs.pad_ui:
		print("FEJL: kampen fulgte ikke med over i mus-layoutet")
		ok = false
	d2.combat._show_actions()
	if not String(d2.combat.prompt.text).contains("1-4"):
		print("FEJL: no help line in the mouse layout: " + d2.combat.prompt.text)
		ok = false
	PadS.note_input(jb)
	await _wait(90)
	if not main.current.in_combat or not UIs.pad_ui:
		print("FEJL: kampen fulgte ikke med tilbage")
		ok = false
	# Byen i controller-layoutet, og skiftet til mus og tilbage.
	Dp.pad_layout = "auto"
	PadS.note_input(jb)
	Gm.goto("town", {})
	await _wait(30)
	var t = main.current
	if not t.pad_mode or t.pad_party.get_child_count() != 4 or t.city_grid.get_child_count() < 7:
		print("FEJL: byens controller-layout ikke bygget")
		ok = false
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_town.png")
	# Ja/Nej-vinduet i controller-stil: B fortryder.
	t._ask_quit()
	await _wait(4)
	var dq: ConfirmationDialog = null
	for ch in t.get_children():
		if ch is ConfirmationDialog:
			dq = ch
	if dq == null or not dq.has_meta("pad_styled"):
		print("FEJL: Exit-vinduet er ikke i controller-stil")
		ok = false
	else:
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/padlayout_exitdlg.png")
		dq.get_cancel_button().pressed.emit()
		await _wait(4)
		if is_instance_valid(dq) and dq.visible:
			print("FEJL: Nej lukker ikke Exit-vinduet")
			ok = false
	PadS.note_input(mm)
	await _wait(90)
	if main.current.pad_mode or UIs.pad_ui:
		print("FEJL: byen skiftede ikke til mus")
		ok = false
	PadS.note_input(jb)
	await _wait(90)
	if not main.current.pad_mode:
		print("FEJL: byen skiftede ikke tilbage til controller")
		ok = false
	Dp.pad_layout = "never"
	await _wait(90)
	if UIs.pad_ui:
		print("FEJL: Never blev ikke fulgt")
		ok = false
	# Alle controllerknapper har eget billede (btn_*.png), og LB er bredere end A.
	var PadH = load("res://scripts/pad_hud.gd")
	for k in PadH.BTN:
		var g = PadH.glyph(k, 16)
		if not (g is TextureRect) or not String(g.texture.resource_path).contains(PadH.BTN[k]):
			print("FEJL: knappen ", k, " har ikke sit billede")
			ok = false
		g.free()
	var ga = PadH.glyph("A", 16)
	var gl = PadH.glyph("LB", 16)
	if gl.custom_minimum_size.x <= ga.custom_minimum_size.x * 1.5:
		print("FEJL: LB er ikke bred: ", gl.custom_minimum_size)
		ok = false
	ga.free()
	gl.free()
	print("OK padlayout" if ok else "FAIL padlayout")
	quit(0 if ok else 1)

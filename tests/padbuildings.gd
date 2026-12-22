extends SceneTree
## The controller screens in the town's buildings: open, LB/RB/D-pad/A work, B closes. Screenshots in /tmp/bld_*.png.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _key(btn: int) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	e.pressed = true
	Input.parse_input_event(e)
	var r := InputEventJoypadButton.new()
	r.button_index = btn
	r.pressed = false
	Input.parse_input_event(r)
func _find_pb(n: Node) -> Node:
	# Only one visible: the sheet (X) has its own hidden PadBuilding lying in town.
	if n.has_method("_detail_vbar") and (n as Control).is_visible_in_tree():
		return n
	for c in n.get_children():
		var f := _find_pb(c)
		if f != null:
			return f
	return null


func _has_text(n: Node, t: String) -> bool:
	if n is Label and (n as Label).text.ends_with(t):
		return true
	for c in n.get_children():
		if _has_text(c, t):
			return true
	return false


func _dialogs(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is AcceptDialog:
			out.append(c)
		out.append_array(_dialogs(c))
	return out


func _run() -> void:
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var Dp = load("res://scripts/display.gd")
	var PadS = load("res://scripts/pad.gd")
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var party := []
	for nm in ["Aldric", "Freya"]:
		party.append(Gm.create_character(nm, DBn.RACES.keys()[0], Gm.start_guild(), stats, "good"))
	Gm.party = party
	Gm.roster = {}
	for c in party:
		Gm.roster[c["name"]] = c
	var ok := true
	var ids: Array = DBn.ITEMS.keys()
	for n in 5:
		party[0]["bag"].append(ids[n])
	DBn.MAPS = [{"w": 30, "h": 30}]
	for nm in ["Kobold", "Giant Rat", "Goblin", "Gnome Thief", "Bat"]:
		DBn.MONSTER_LIST.append({"name": nm, "mlevel": 1})
	Dp.pad_layout = "always"
	PadS.layout_pad = true
	Gm.goto("town", {})
	await _wait(20)
	# X opens the character sheet and bag in town; B closes.
	_key(JOY_BUTTON_X)
	await _wait(6)
	if not main.current.pad_sheet:
		print("FEJL: X åbnede ikke karakterark og taske i byen")
		ok = false
	_key(JOY_BUTTON_B)
	await _wait(6)
	if main.current.pad_sheet:
		print("FEJL: B lukkede ikke arket i byen")
		ok = false
	# Join with a controller: Y opens the list, A asks for the password on the keyboard.
	var bj: Dictionary = Gm.create_character("Bjorn", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	bj["pw"] = Gm.pw_hash("Q")
	Gm.roster["Bjorn"] = bj
	_key(JOY_BUTTON_Y)
	await _wait(10)
	if not main.current.has_popup():
		print("FEJL: Y åbner ikke Join")
		ok = false
	_key(JOY_BUTTON_A)
	await _wait(4)
	_key(JOY_BUTTON_START)   # empty password: wrong
	await _wait(4)
	if Gm.in_party("Bjorn") or not main.current.has_popup():
		print("FEJL: forkert kode gav adgang eller lukkede listen")
		ok = false
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/bld_join.png")
	_key(JOY_BUTTON_A)
	await _wait(4)
	_key(JOY_BUTTON_A)   # Q
	await _wait(2)
	_key(JOY_BUTTON_START)
	await _wait(6)
	if not Gm.in_party("Bjorn") or not main.current.has_popup():
		print("FEJL: Join med kode virkede ikke (eller menuen lukkede)")
		ok = false
	# The Leave tab in the same menu: A on Bjorn.
	var pb = main.current._popup.get_meta("pad_building")
	pb.step_tab(1)
	await _wait(3)
	pb._select(2)
	await _wait(2)
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/bld_leave.png")
	_key(JOY_BUTTON_A)
	await _wait(5)
	if Gm.in_party("Bjorn") or Gm.party.size() != 2:
		print("FEJL: Leave i Party-menuen virkede ikke")
		ok = false
		if Gm.in_party("Bjorn"):
			Gm.party.pop_back()
	_key(JOY_BUTTON_B)
	await _wait(6)
	if main.current.has_popup():
		print("FEJL: B lukker ikke Party-menuen")
		ok = false
	Gm.active = 0
	await _wait(5)
	for b in ["shop", "guild", "temple", "bank", "seer", "confine", "tavern"]:
		Gm.goto(b, {})
		await _wait(15)
		if b == "shop":
			# The right stick must reach the item card's own scroll box, not only plain text.
			var spb := _find_pb(root)
			var card := VBoxContainer.new()
			var sc := ScrollContainer.new()
			card.add_child(sc)
			spb.detail_box.add_child(card)
			spb.detail.visible = false
			spb.detail_box.visible = true
			if spb._detail_vbar() != sc.get_v_scroll_bar():
				print("FEJL: højre pind kan ikke rulle butikkens genstandskort")
				ok = false
			spb._show_sel()
		if b == "guild":
			# A level made in the guild shows on the party card at once, not only after leaving.
			var c0: Dictionary = Gm.party[0]
			c0["xp"] = Gm.xp_needed(c0)
			c0["gold"] = Gm.level_fee(c0) + 1000
			var gpb := _find_pb(root)
			gpb._run_action(Callable(main.current._popup, "_make_level"))
			await _wait(5)
			var lvl := int(c0["level"])
			if lvl < 2 or not _has_text(main.current.pad_party, " %d" % lvl):
				print("FEJL: kortet viser ikke det nye niveau (", lvl, ")")
				ok = false
			for d in _dialogs(root):
				d.queue_free()
			await _wait(3)
		if b in ["shop", "bank"]:
			_key(JOY_BUTTON_RIGHT_SHOULDER)
			await _wait(5)
			_key(JOY_BUTTON_DPAD_DOWN)
			await _wait(5)
		if b == "bank":
			_key(JOY_BUTTON_A)
			await _wait(5)
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("/tmp/bld_%s.png" % b)
		_key(JOY_BUTTON_B)
		await _wait(10)
		if main.current.has_popup():
			print("FEJL: B lukkede ikke ", b)
			ok = false
	if Gm.bank_items.size() != 1:
		print("FEJL: banken fik ikke tingen (", Gm.bank_items.size(), ")")
		ok = false
	print("OK padbuildings" if ok else "FAIL padbuildings")
	quit()

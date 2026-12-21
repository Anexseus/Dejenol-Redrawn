extends SceneTree
## Drag and drop of items: give to another in the party, sell in the store, and Give to in the right-click menu.
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT; e.pressed = pressed; e.position = pos; e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(e)
var _last := Vector2.ZERO
func _move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = pos - _last; _last = pos
	e.position = pos; e.global_position = pos; e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)
func _drag(from0: Vector2, to0: Vector2) -> void:
	var from: Vector2 = root.get_final_transform() * from0
	var to: Vector2 = root.get_final_transform() * to0
	_move(from); await _wait(2)
	_mouse(from, true); await _wait(2)
	print("  under musen: ", root.gui_get_hovered_control(), " fokus ", root.gui_get_focus_owner())
	for t in 12:
		_move(from.lerp(to, (t + 1) / 12.0)); await _wait(1)
		if t == 3: print("  trækker: ", root.gui_is_dragging())
	await _wait(2)
	_mouse(to, false); await _wait(4)
func _run() -> void:
	Input.use_accumulated_input = false
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(5)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var b: Dictionary = Gm.create_character("Bo", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	var ids := []
	for id in DBn.ITEMS:
		if DBn.ITEMS[id].get("mordor", false) and Gm.base_of(id) == id and int(DBn.ITEMS[id].get("price", 0)) > 50 and ids.size() < 3:
			ids.append(id)
	for id in ids:
		Gm.add_charges(a, id, Gm.full_charges(id), 3)
		a["bag"].append(id)
	Gm.party = [a, b]; Gm.roster = {"Ann": a, "Bo": b}; Gm.active = 0
	Gm.goto("town", {})
	await _wait(10)
	var town = main.current
	# 1) real mouse drag: first item in Ann's bag -> Bo's name
	var il: ItemList = town.sheets.item_list
	var r := il.get_item_rect(il.item_count - 1)
	var from := il.get_global_rect().position + r.get_center()
	var bo_btn: Control = town.party_box.get_child(1).get_child(0)
	print("Bo-knap: ", (bo_btn as Button).text)
	print("drag_item direkte: ", town.sheets._drag_item(r.get_center()) != null, " xf ", root.get_final_transform(), " size ", root.size, " vis ", root.get_visible_rect())
	var to := bo_btn.get_global_rect().get_center()
	var before := [a["bag"].size(), b["bag"].size()]
	await _drag(from, to)
	print("træk til Bo: Ann ", before[0], "->", a["bag"].size(), "  Bo ", before[1], "->", b["bag"].size())
	root.get_texture().get_image().save_png("/tmp/drag_give.png")
	# 2) the right-click menu has Give to
	town.sheets._set_otab("items")
	await _wait(3)
	il = town.sheets.item_list
	il.item_clicked.emit(il.item_count - 1, Vector2(10, 5), MOUSE_BUTTON_RIGHT)
	await _wait(3)
	var pm: PopupMenu = null
	for c in il.get_children():
		if c is PopupMenu: pm = c
	var labels := []
	for i in pm.item_count: labels.append(pm.get_item_text(i))
	print("menu: ", labels)
	var sub: PopupMenu = pm.get_node("give")
	print("undermenu: ", sub.get_item_text(0))
	sub.id_pressed.emit(0)
	await _wait(3)
	print("efter Give to: Ann ", a["bag"].size(), "  Bo ", b["bag"].size())
	# 3) the store: drag Bo's item? no - Ann giving back is tested; sell Ann's last item by dragging
	b["bag"].clear(); b["chg"] = {}; b["idl"] = {}
	Gm.add_charges(a, ids[0], Gm.full_charges(ids[0]), 3); a["bag"].append(ids[0])
	var cslot: String = String(DBn.SLOTS[1])
	a[cslot] = ids[1]; a["cursed"] = {cslot: true}
	Gm.goto("shop", {})
	await _wait(30)
	var shop = null
	for n in root.find_children("*", "Control", true, false):
		if n.has_meta("popup") and String(n.get_meta("popup")) == "shop":
			shop = n
	# The store's Objects & Spells is moved, so the list is not under the store window.
	var ow: Control = shop.sheets.obj_win
	ow.global_position = Vector2(4, 440)
	await _wait(3)
	il = shop.sheets.item_list
	r = il.get_item_rect(il.item_count - 1)
	from = il.get_global_rect().position + r.get_center()
	to = shop.store_win.get_global_rect().get_center()
	for kk in a["bag"].size():
		shop.sell_opt.select(kk); shop._update_left()
		print("  plads ", kk, " ", a["bag"][kk], " idl ", Gm.id_level_at(a, kk), " pris ", shop._sell_price(String(a["bag"][kk])), " felt ", shop.value_field.text)
	var g0: int = Gm.gold
	var n0: int = a["bag"].size()
	await _drag(from, to)
	print("vælg ved træk: taske ", n0, "->", a["bag"].size(), " guld ", g0, "->", Gm.gold, " valgt ", shop.sell_opt.selected, " besked ", shop.msg_label.text)
	root.get_texture().get_image().save_png("/tmp/drag_shop.png")
	# cursed item you wear -> the Uncurse box
	il = shop.sheets.item_list
	var si := -1
	for q in shop.sheets.item_rows.size():
		if String(shop.sheets.item_rows[q]["kind"]) == "slot": si = q
	r = il.get_item_rect(si)
	from = il.get_global_rect().position + r.get_center()
	shop.cursed_opt.select(0)
	await _drag(from, shop.uncurse_box.get_global_rect().get_center())
	print("uncurse ved træk: valgt ", shop.cursed_opt.selected, " af ", shop.cursed_rows, " slot ", cslot, " besked ", shop.msg_label.text, " stadig på ", a[cslot] == ids[1])
	# the same item to the Sell box gives a message
	await _drag(from, shop.sell_box.get_global_rect().get_center())
	print("worn til sell: ", shop.msg_label.text)
	print("FÆRDIG")
	quit()

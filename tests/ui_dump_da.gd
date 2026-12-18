extends SceneTree
## Samler alle synlige tekster i brugerfladen (til oversættelse).
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
var seen := {}
func _collect(n: Node) -> void:
	for c in n.find_children("*", "", true, false):
		var vals := []
		if c is Button or c is Label: vals.append(c.atr(c.text) if c is Control else c.text)
		if c is Control: vals.append(c.tooltip_text)
		if c is LineEdit: vals.append(c.placeholder_text)
		if c is Window: vals.append(c.atr(c.title) if c is Control else c.title)
		if c is AcceptDialog: vals.append(c.dialog_text); vals.append(c.ok_button_text)
		if c is OptionButton:
			for i in c.item_count: vals.append(c.get_item_text(i))
		if c is PopupMenu:
			for i in c.item_count: vals.append(c.get_item_text(i))
		if c is TabBar:
			for i in c.tab_count: vals.append(c.get_tab_title(i))
		for v in vals:
			var s := String(v).strip_edges()
			if s != "" and s.length() < 300: seen[s] = true
func _run() -> void:
	Lang.set_language("da")
	var DBn = root.get_node("DB")
	var Gm = root.get_node("Game")
	var res: Dictionary = MordorImport.import_folder("/mnt/user-data/uploads/Mordor/mordor")
	DBn.apply_mordor(res["data"])
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(8)
	_collect(root)
	var t = main.current
	for f in ["_show_create", "_show_options", "_show_help", "_show_about", "_show_records", "_show_load", "_show_delete", "_show_pw", "_show_list", "_show_exchange"]:
		if t.has_method(f):
			t.call(f); await _wait(4); _collect(root)
			if t.has_method("_close"): t._close(); await _wait(2)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	var a: Dictionary = Gm.create_character("Ann", DBn.RACES.keys()[0], Gm.start_guild(), stats, "good")
	Gm.party = [a]; Gm.roster = {"Ann": a}; Gm.active = 0
	Gm.goto("town", {}); await _wait(10); _collect(root)
	var town = main.current
	for tab in ["items", "spells", "companions"]:
		town.sheets._set_otab(tab); await _wait(2); _collect(root)
	for p in ["shop", "guild", "temple", "bank", "seer", "confine", "tavern", "inn"]:
		Gm.goto(p, {}); await _wait(15); _collect(root); root.get_texture().get_image().save_png("/tmp/da_%s.png" % p)
	Gm.goto("dungeon", {}); await _wait(15); _collect(root); root.get_texture().get_image().save_png("/tmp/da_dungeon.png")
	var keys := seen.keys(); keys.sort()
	var f := FileAccess.open("/tmp/ui_dump_da.txt", FileAccess.WRITE)
	for k in keys: f.store_line(String(k).c_escape())
	f.close()
	print("DUMP ", keys.size())
	quit()

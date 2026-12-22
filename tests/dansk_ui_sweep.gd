extends SceneTree
## Danish mode: walks the title screen, the town, every building and the dungeon in both the
## mouse and the controller layout and prints every text on screen as "UI| <screen> | <text>".
## Not in CI; used to proofread the Danish and to find text that is still English.

var seen := {}
var where := ""


func _initialize() -> void:
	call_deferred("_run")


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _emit(t: String) -> void:
	for line in t.split("\n"):
		var s := line.strip_edges()
		if s.length() < 2 or seen.has(s):
			continue
		seen[s] = true
		print("UI| ", where, " | ", s)


func _dump(n: Node) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible:
		return
	if n is Window and n != root and not (n as Window).visible:
		return
	if n is Window:
		_emit(n.atr((n as Window).title))
	if n is AcceptDialog:
		_emit(n.atr((n as AcceptDialog).dialog_text))
	if n is Control:
		var tip := String((n as Control).tooltip_text)
		if tip != "":
			_emit("(tip) " + n.atr(tip).replace("\n", " / "))
	if n is RichTextLabel:
		_emit((n as RichTextLabel).get_parsed_text())
	elif n is Label:
		_emit(n.atr((n as Label).text))
	elif n is OptionButton:
		for i in (n as OptionButton).item_count:
			_emit(n.atr((n as OptionButton).get_item_text(i)))
	elif n is Button:
		_emit(n.atr((n as Button).text))
	elif n is LineEdit:
		_emit(n.atr((n as LineEdit).placeholder_text))
	elif n is ItemList:
		for i in (n as ItemList).item_count:
			_emit(n.atr((n as ItemList).get_item_text(i)))
	elif n is TabBar:
		for i in (n as TabBar).tab_count:
			_emit(n.atr((n as TabBar).get_tab_title(i)))
	elif n is PopupMenu:
		for i in (n as PopupMenu).item_count:
			_emit(n.atr((n as PopupMenu).get_item_text(i)))
	for c in n.get_children():
		_dump(c)


func _snap(tag: String) -> void:
	where = tag
	await _wait(8)
	_dump(root)


func _run() -> void:
	var db = root.get_node("DB")
	var game = root.get_node("Game")
	var disp = load("res://scripts/display.gd")
	var pad = load("res://scripts/pad.gd")
	var ui = load("res://scripts/ui.gd")
	Lang.set_language("da")
	var path := "/mnt/user-data/uploads/Mordor/mordor_data.json"
	if FileAccess.file_exists(path):
		db.apply_mordor(JSON.parse_string(FileAccess.get_file_as_string(path)))
	db.mordor_loaded = true
	root.size = Vector2i(1600, 900)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(8)
	var stats := {"str": 17, "int": 16, "wis": 16, "con": 16, "cha": 15, "dex": 17}
	for padded in [false, true]:
		disp.pad_layout = "always" if padded else "never"
		pad.layout_pad = padded
		ui.pad_ui = padded
		var lay := "pad" if padded else "mus"
		game.party = []
		game.goto("title", {})
		await _snap(lay + " title")
		for fn in ["_show_create", "_show_load", "_show_list", "_show_delete", "_show_pw", "_show_help",
				"_show_about", "_show_options", "_show_records", "_show_exchange"]:
			game.goto("title", {})
			await _wait(6)
			var title = main.current
			if title.has_method(fn):
				title.call(fn)
				await _snap(lay + " title" + fn)
		var party := []
		for nm in ["Aldric", "Freya"]:
			party.append(game.create_character(nm, db.RACES.keys()[0], game.start_guild(), stats, "good"))
		game.party = party
		game.roster = {}
		for c in party:
			game.roster[c["name"]] = c
		game.active = 0
		var ids: Array = db.ITEMS.keys()
		for n in mini(8, ids.size()):
			party[0]["bag"].append(ids[n])
		party[0]["ail"] = {"seeinv": 1, "levitate": 1, "protect": 2, "invis": 1, "poison": 1}
		var keep_maps = db.MAPS
		if db.MAPS.is_empty():
			db.MAPS = [{"w": 30, "h": 30}]
		for scr in ["town", "shop", "guild", "temple", "bank", "seer", "confine", "tavern"]:
			game.goto("town", {})
			await _wait(10)
			if scr != "town":
				game.goto(scr, {})
			await _snap(lay + " " + scr)
			if scr == "town" and not padded:
				var town = main.current
				for tab in ["items", "spells", "comp"]:
					town.sheets._set_otab(tab)
					await _snap(lay + " town " + tab)
				for tab in ["look", "buffers", "misc", "stats", "resist", "char", "guild"]:
					town.sheets._set_tab(tab)
					await _snap(lay + " town " + tab)
				town.open_options()
				await _snap(lay + " town options")
				game.goto("town", {})
				await _wait(10)
				load("res://scripts/library_dialog.gd").open(main.current)
				await _snap(lay + " library")
				game.goto("town", {})
				await _wait(10)
				main.current._exp_info()
				await _snap(lay + " exp info")
				main.current._help()
				await _snap(lay + " town help")
		db.MAPS = keep_maps
		game.goto("town", {})
		await _wait(10)
		game.depth = 1
		game.goto("dungeon", {})
		await _wait(30)
		await _snap(lay + " dungeon")
		var d = main.current
		if d.has_method("_start_combat") and db.MONSTERS.has(1):
			var gs: Array = [[game.def_id(db.MONSTERS[1][0]), 3]]
			var mons: Array = game.monsters_from_groups(gs)
			for m in mons:
				m["hp"] = 99999
			d._start_combat(mons, false)
			await _snap(lay + " combat")
	print("SWEEP DONE")
	Lang.set_language("en")
	quit()

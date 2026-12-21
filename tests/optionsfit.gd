extends SceneTree
## Begge Options-vinduer (hovedmenuen og inde i spillet) skal passe på skærmen i spillets
## grundstørrelse (1422×800), så OK-knappen altid kan nås, på engelsk og på dansk. Gruppen
## "Original Bugs" skal have alle otte rettelser i begge vinduer, slået fra som standard, og
## et flueben skal slå indstillingen til og gemme den. Vinduerne har faner som controllerens
## Options (Lyd, Skærm, Spil, Original Bugs, Andet; hovedmenuen også Mordor-data), og hver fane
## skal passe på skærmen.
var fails := 0
const FIXES := ["Fix: Monster Defense", "Fix: Chest Trap Resistance", "Fix: Monster Spell Damage",
	"Fix: Thief's Reach", "Fix: Companion Spells", "Fix: Companion Stoning", "Fix: Monster Class Odds",
	"Fix: Forfeit Quest Hit Points"]
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _find_ok(n: Node) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text.replace("_", "").strip_edges() == "OK":
			return b
	return null
func _named(n: Node, text: String) -> CheckBox:
	for b in n.find_children("*", "CheckBox", true, false):
		if (b as CheckBox).text == text:
			return b
	return null
## Alle otte rettelser findes, står inden for skærmen og har en forklaring.
func _all_fixes(n: Node, vis: Rect2, where: String) -> void:
	var missing := []
	var outside := []
	var no_tip := []
	for f in FIXES:
		var cb := _named(n, f)
		if cb == null:
			missing.append(f)
			continue
		if not vis.encloses(cb.get_global_rect()):
			outside.append(f)
		if cb.tooltip_text.strip_edges() == "":
			no_tip.append(f)
	_ok(missing.is_empty(), "%s: alle otte rettelser findes (%s)" % [where, ", ".join(missing)])
	_ok(outside.is_empty(), "%s: alle rettelser er på skærmen (%s)" % [where, ", ".join(outside)])
	_ok(no_tip.is_empty(), "%s: alle rettelser har en forklaring (%s)" % [where, ", ".join(no_tip)])
## Hver fane vises for sig, og OK er på skærmen på alle faner. Slutter på Original Bugs.
func _tabs(tabs, n: Node, vis: Rect2, where: String, want: Array) -> void:
	_ok(tabs != null, "%s: vinduet har faner" % where)
	if tabs == null:
		return
	_ok(tabs.ids() == want, "%s: fanerne er %s (%s)" % [where, want, tabs.ids()])
	var bad := []
	for id in tabs.ids():
		tabs.select(id)
		await _wait(2)
		var shown := 0
		for p in tabs.holder.get_children():
			if (p as Control).visible:
				shown += 1
		var ok := _find_ok(n)
		if shown != 1 or ok == null or not vis.encloses(ok.get_global_rect()):
			bad.append(id)
	_ok(bad.is_empty(), "%s: én side ad gangen, og OK er på skærmen (%s)" % [where, ", ".join(bad)])
	tabs.select("bugs")
	await _wait(2)
func _run() -> void:
	var L = load("res://scripts/lang.gd")
	var D = load("res://scripts/display.gd")
	var was_lang: String = L.lang()
	root.size = Vector2i(1422, 800)
	var vis := root.get_visible_rect()
	# Standard: alt er slået fra, så spillet opfører sig som originalen.
	var fresh := true
	for f in D.BUG_FIXES:
		if D.bug_fix(String(f[0])) and not FileAccess.file_exists(D.PATH):
			fresh = false
	_ok(fresh, "uden gemte indstillinger er alle rettelser slået fra")
	_ok(D.BUG_FIXES.size() == FIXES.size(), "listen har otte rettelser (%d)" % D.BUG_FIXES.size())
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(10)
	for lang in ["en", "da"]:
		L.set_language(lang)
		var t = main.get_child(main.get_child_count() - 1)
		t._show_options()
		await _wait(5)
		var ok := _find_ok(t.dbox.get_parent().get_parent())
		_ok(ok != null and vis.encloses(ok.get_global_rect()), "hovedmenuen (%s): OK er på skærmen" % lang)
		await _tabs(t.opt_tabs, t.dbox.get_parent().get_parent(), vis, "hovedmenuen (%s)" % lang,
			["sound", "display", "play", "bugs", "other", "data"])
		_all_fixes(t.dbox, vis, "hovedmenuen (%s)" % lang)
		t._close()
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(host)
		var d = load("res://scripts/options_dialog.gd").open(host)
		await _wait(5)
		ok = _find_ok(d)
		_ok(ok != null and vis.encloses(ok.get_global_rect()), "i spillet (%s): OK er på skærmen" % lang)
		await _tabs(d.tabs, d, vis, "i spillet (%s)" % lang, ["sound", "display", "play", "bugs", "other"])
		_all_fixes(d, vis, "i spillet (%s)" % lang)
		if lang == "en":
			# Et flueben slår indstillingen til (og fra igen), og den gemmes.
			var was: bool = D.fix_theft
			var cb := _named(d, "Fix: Thief's Reach")
			if cb != null:
				cb.button_pressed = not was
				_ok(D.fix_theft == (not was), "fluebenet skifter indstillingen")
				var saved = JSON.parse_string(FileAccess.get_file_as_string(D.PATH))
				_ok(typeof(saved) == TYPE_DICTIONARY and bool(saved.get("fix_theft", was)) == (not was), "indstillingen gemmes")
				cb.button_pressed = was
				_ok(D.fix_theft == was, "og kan slås tilbage")
		d.close()
		host.queue_free()
		await _wait(3)
	L.set_language(was_lang)
	print("FEJL: %d" % fails)
	quit(1 if fails > 0 else 0)

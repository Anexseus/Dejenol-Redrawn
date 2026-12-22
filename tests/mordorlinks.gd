extends SceneTree
## The Mordor Data page in Options links to the free demo and to the page that sells the full
## game, in English and Danish, and everything on the page fits on the screen.
var fails := 0
func _initialize() -> void:
	call_deferred("_run")
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _ok(c: bool, what: String) -> void:
	print(("OK   " if c else "FAIL ") + what)
	if not c:
		fails += 1
func _btn(n: Node, text: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if n.tr((b as Button).text).replace("_", "").strip_edges() == text:
			return b
	return null
func _run() -> void:
	var L = load("res://scripts/lang.gd")
	var was: String = L.lang()
	root.size = Vector2i(1422, 800)
	var vis := root.get_visible_rect()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(10)
	for lang in ["en", "da"]:
		L.set_language(lang)
		var t = main.get_child(main.get_child_count() - 1)
		t._show_options()
		t.opt_tabs.select("data")
		await _wait(5)
		for want in [["Download Free Demo", "Hent gratis demo", t.MORDOR_DEMO_URL],
				["Buy the Full Game…", "Køb det fulde spil…", t.MORDOR_PAGE_URL]]:
			var name: String = want[1] if lang == "da" else want[0]
			var b := _btn(t.dbox, name)
			_ok(b != null and b.is_visible_in_tree() and not b.disabled and vis.encloses(b.get_global_rect()),
				"%s: the button \"%s\" is on the screen" % [lang, name])
			_ok(b != null and b.tooltip_text == want[2] and String(want[2]).begins_with("https://"),
				"%s: it shows where it leads" % lang)
		var ok := _btn(t.dbox.get_parent().get_parent(), "OK")
		_ok(ok != null and vis.encloses(ok.get_global_rect()), "%s: OK is on the screen" % lang)
		t._close()
		await _wait(3)
	L.set_language(was)
	print("Errors: %d" % fails)
	quit(1 if fails > 0 else 0)
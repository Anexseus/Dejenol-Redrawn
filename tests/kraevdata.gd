extends SceneTree
## The game needs Mordor 1.1 data: without it Create/Load/Run are grey, Options opens by itself,
## and the button "Use built-in data" no longer exists. With data the buttons work again.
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
		if (b as Button).text.replace("_", "").strip_edges() == text:
			return b
	return null
func _run() -> void:
	var db = root.get_node("DB")
	var game = root.get_node("Game")
	db.use_base()
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(30)
	db.use_base()
	game.loaded = ""   # Create/Load are only on the menu without a loaded character
	game.goto("title", {})
	await _wait(10)
	var title: Node = main.find_children("*", "Control", true, false).filter(func(n): return n.get_script() != null and String(n.get_script().resource_path).ends_with("screens/title.gd"))[0]
	_ok(not db.mordor_loaded, "ingen Mordor-data indlæst")
	var cb := _btn(title, "Create a Character")
	_ok(cb != null and cb.disabled, "Create a Character er gråt uden data")
	_ok(title.dlg_name == "Options", "Options åbnes af sig selv uden data (%s)" % title.dlg_name)
	_ok(_btn(title, "Use built-in data") == null and _btn(title, "Brug spillets egne data") == null,
		"knappen til spillets egne data findes ikke")
	title._show_create()
	_ok(title.dlg_name == "Options", "Create uden data viser Options i stedet")
	# With data (as after loading) the button becomes active.
	db.mordor_loaded = true
	title._update_play()
	_ok(not cb.disabled, "Create a Character virker, når dataene er indlæst")
	db.mordor_loaded = false
	print("Fejl i alt: %d" % fails)
	quit(1 if fails > 0 else 0)

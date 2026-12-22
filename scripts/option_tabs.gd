class_name OptionTabs
extends VBoxContainer
## Tabs for the Options windows with mouse and keyboard, with the same tabs as the controller's
## PadOptions (Sound, Display, Game, Original Bugs, Other). The pages are all built at once, so
## the fields keep their values, and only the selected one is shown. The area is as large as the
## largest page, so the window does not jump when you change tab.
## Ctrl+Tab / Ctrl+Shift+Tab (and Ctrl+PgDn / Ctrl+PgUp) change tab with the keyboard.

## The last selected tab per window (for example "title" and "game"), so the window opens where you left off.
static var last_tab := {}

var key := ""
var current := ""
var bar: HBoxContainer
var holder: VBoxContainer
var _pages: Array = []   # [id, title, page]


static func make(window_key: String) -> OptionTabs:
	var t := OptionTabs.new()
	t.key = window_key
	return t


func _init() -> void:
	add_theme_constant_override("separation", 8)
	bar = UI.hbox(4)
	add_child(bar)
	holder = UI.vbox(8)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(holder)


## Add a tab and return its page (a VBoxContainer that the content goes in).
func add_page(id: String, title: String) -> VBoxContainer:
	var pg := UI.vbox(8)
	pg.name = "Page_" + id
	pg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(pg)
	_pages.append([id, title, pg])
	return pg


func page(id: String) -> VBoxContainer:
	for p in _pages:
		if String(p[0]) == id:
			return p[2]
	return null


func ids() -> Array:
	var out := []
	for p in _pages:
		out.append(String(p[0]))
	return out


func _ready() -> void:
	# The pages are still all visible: measure them before they are hidden (runs before the next frame is drawn).
	_fit.call_deferred()


func _fit() -> void:
	var big := Vector2.ZERO
	for p in _pages:
		var page_node: Control = p[2]
		page_node.visible = true
		var m := page_node.get_combined_minimum_size()
		big = Vector2(maxf(big.x, m.x), maxf(big.y, m.y))
	holder.custom_minimum_size = big
	# The page's last group is stretched to the bottom, so all tabs have pages of the same size.
	for p in _pages:
		var kids := (p[2] as Node).get_children()
		if kids.is_empty():
			continue
		var last := kids[-1] as Control
		last.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if last is VBoxContainer and last.get_child_count() > 1 and last.get_child(1) is PanelContainer:
			(last.get_child(1) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var want := current
	if want == "":
		want = String(last_tab.get(key, ""))
	if page(want) == null and not _pages.is_empty():
		want = String(_pages[0][0])
	current = ""
	select(want)


## Show the tab `id`. Can be called before the window is shown (for example to open on Mordor Data).
func select(id: String) -> void:
	if page(id) == null:
		return
	current = id
	if key != "":
		last_tab[key] = id
	if not is_node_ready():
		return
	for p in _pages:
		(p[2] as Control).visible = String(p[0]) == id
	UI.clear(bar)
	for p in _pages:
		var b := UI.tab_button(String(p[1]), String(p[0]) == id, select.bind(String(p[0])))
		b.focus_mode = Control.FOCUS_NONE
		b.name = "Tab_" + String(p[0])
		bar.add_child(b)


func step(d: int) -> void:
	var list := ids()
	if list.is_empty():
		return
	var i := list.find(current)
	select(String(list[posmod(i + d, list.size())]))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or not k.ctrl_pressed:
		return
	var d := 0
	match k.keycode:
		KEY_TAB:
			d = -1 if k.shift_pressed else 1
		KEY_PAGEDOWN:
			d = 1
		KEY_PAGEUP:
			d = -1
	if d != 0:
		get_viewport().set_input_as_handled()
		step(d)

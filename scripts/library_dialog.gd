class_name LibraryDialog
extends CenterContainer
## The Library (frmLibrary via OpenDejenol): everything the guilds' adventurers have written down about
## monsters and items. Shared by all characters. Only records with a grade above 0 are shown, and the page
## tells more the better the monster or item is known (Game.lib_monster_text/lib_item_text).

var mode := "monsters"
var entries: Array = []   # [name, key] for the shown list
var search: LineEdit
var list: ItemList
var text: RichTextLabel
var pic: TextureRect
var count_label: Label
var tabs: HBoxContainer
var _was_paused := false


static func open(parent: Node) -> LibraryDialog:
	var d := LibraryDialog.new()
	parent.add_child(d)
	return d


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 50
	_was_paused = get_tree().paused
	get_tree().paused = true
	if UI.pad_ui:
		_build_pad()
		return
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var win := UI.window("The Library")
	add_child(win)
	var vp := get_viewport().get_visible_rect().size
	var body := UI.vbox(8)
	body.custom_minimum_size = Vector2(minf(960.0, vp.x - 60.0), minf(640.0, vp.y - 90.0))
	UI.window_body(win).add_child(body)

	tabs = UI.hbox(0)
	body.add_child(tabs)
	var top := UI.hbox(8)
	body.add_child(top)
	top.add_child(UI.label(Lang.t("Søg:"), 15))
	search = LineEdit.new()
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t): _fill())
	top.add_child(search)
	count_label = UI.label("", 13, UI.DIM)
	top.add_child(count_label)

	var cols := HSplitContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(cols)
	list = ItemList.new()
	list.custom_minimum_size.x = 260
	list.add_theme_font_size_override("font_size", 15)
	list.item_selected.connect(func(i): _show(i))
	cols.add_child(list)
	var page := PanelContainer.new()
	# Parchment like the rest of the window (the bright yellow box was too harsh on the whole page).
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.9, 0.82, 0.64)
	ps.set_content_margin_all(10)
	ps.border_color = UI.SHADOW
	ps.set_border_width_all(1)
	page.add_theme_stylebox_override("panel", UI.skinned_or("field", ps))
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(page)
	var pv := UI.hbox(12)
	page.add_child(pv)
	# Picture of the monster (or the item) next to the text.
	pic = TextureRect.new()
	pic.custom_minimum_size = Vector2(180, 180)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pv.add_child(pic)
	text = RichTextLabel.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.bbcode_enabled = false
	text.scroll_active = true
	text.selection_enabled = true
	text.add_theme_color_override("default_color", UI.TEXT)
	text.add_theme_font_size_override("normal_font_size", 16)
	pv.add_child(text)

	var row := UI.hbox(8)
	body.add_child(row)
	row.add_child(UI.wrap_label(Lang.t("Biblioteket deles af alle dine karakterer. Monstre kommer ind, når I ser dem for hvad de er; ting, når de er næsten eller helt identificeret."), 12, UI.DIM))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	row.add_child(UI.access(UI.button("Exit", close, 110), "x"))
	set_mode("monsters")
	search.grab_focus.call_deferred()


func close() -> void:
	get_tree().paused = _was_paused
	queue_free()


func set_mode(m: String) -> void:
	mode = m
	UI.clear(tabs)
	for t in [["monsters", "Monsters"], ["items", "Items"]]:
		tabs.add_child(UI.tab_button(t[1], mode == t[0], set_mode.bind(t[0])))
	_fill()


## All records with a grade, sorted by name (FRMLIBRA.BAS: "If IdLevel Then AddItem").
static func known_entries(kind: String) -> Array:
	var out := []
	if kind == "monsters":
		for m in Game.monster_table():
			if int(Game.lib_monster(int(m.get("ref", -1))).get("k", 0)) > 0:
				out.append([String(m["name"]), int(m["ref"])])
	else:
		for k in Game.library:
			if not String(k).begins_with("i:"):
				continue
			var id := String(k).substr(2)
			if DB.ITEMS.has(id) and int(Game.library[k].get("k", 0)) > 0:
				out.append([String(DB.ITEMS[id]["name"]), id])
	out.sort_custom(func(a, b): return String(a[0]).naturalnocasecmp_to(String(b[0])) < 0)
	return out


func _fill() -> void:
	var q := search.text.strip_edges().to_lower()
	entries = []
	list.clear()
	var all := known_entries(mode)
	for e in all:
		if q == "" or String(e[0]).to_lower().contains(q):
			entries.append(e)
			list.add_item(String(e[0]))
	count_label.text = "%d / %d" % [entries.size(), all.size()]
	if entries.is_empty():
		text.text = "Nothing has been recorded yet." if all.is_empty() else ""
		pic.visible = false
	else:
		list.select(0)
		_show(0)


func _show(i: int) -> void:
	if i < 0 or i >= entries.size():
		return
	var key = entries[i][1]
	pic.texture = null
	if mode == "monsters":
		for m in Game.monster_table():
			if int(m.get("ref", -1)) == int(key):
				text.text = Game.lib_monster_text(m)
				pic.texture = MordorPics.monster_texture(m)
				break
	else:
		text.text = Game.lib_item_text(String(key))
		pic.texture = MordorPics.item_icon(String(key), Game.id_level(String(key)) < 2)
	pic.visible = pic.texture != null
	text.scroll_to_line(0)


func _input(event: InputEvent) -> void:
	if pad != null:
		return   # PadBuilding handles the controller
	var jb := event as InputEventJoypadButton
	if jb != null and jb.pressed:
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				get_viewport().set_input_as_handled()
				close()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				set_mode("items" if mode == "monsters" else "monsters")
			JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				if entries.is_empty():
					return
				var sel := list.get_selected_items()
				var j := int(sel[0]) if not sel.is_empty() else 0
				j = clampi(j + (1 if jb.button_index == JOY_BUTTON_DPAD_DOWN else -1), 0, entries.size() - 1)
				list.select(j)
				list.ensure_current_is_visible()
				_show(j)
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


# --- Controller (UI.pad_ui): like the buildings, monsters and items as tabs ------------------

var pad: PadBuilding


func _build_pad() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.custom_minimum_size = get_viewport().get_visible_rect().size
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_meta("pad_hidden", true)
	add_child(shade)
	pad = PadBuilding.new()
	var vs := get_viewport().get_visible_rect().size
	pad.custom_minimum_size = Vector2(minf(vs.x * 0.9, 1300.0), vs.y * 0.86)
	add_child(pad)
	pad.setup(self, "The Library", "")


func pad_gold() -> bool:
	return false


func pad_no_chars() -> void:
	pass


func pad_back() -> bool:
	close()
	return true


func pad_back_text() -> String:
	return "Close"


func pad_tabs() -> Array:
	return [["monsters", "Monsters"], ["items", "Items"]]


func pad_rows(tab: String) -> Array:
	var out := []
	for e in known_entries(tab):
		var r := {"text": String(e[0]), "key": str(e[1]), "id": e[1]}
		if tab == "items":
			r["icon_fn"] = MordorPics.item_icon.bind(String(e[1]), Game.id_level(String(e[1])) < 2)
		out.append(r)
	return out


func pad_message() -> String:
	return Lang.t("Biblioteket deles af alle dine karakterer. Monstre kommer ind, når I ser dem for hvad de er; ting, når de er næsten eller helt identificeret.")


func _monster(ref: int) -> Dictionary:
	for m in Game.monster_table():
		if int(m.get("ref", -1)) == ref:
			return m
	return {}


func pad_detail(tab: String, r: Dictionary) -> String:
	if r.is_empty():
		return "Nothing has been recorded yet."
	var t := Game.lib_monster_text(_monster(int(r["id"]))) if tab == "monsters" else Game.lib_item_text(String(r["id"]))
	return t.replace("[", "[lb]")


func pad_detail_pic(tab: String, r: Dictionary) -> Texture2D:
	if tab == "monsters":
		var m := _monster(int(r["id"]))
		return MordorPics.monster_texture(m) if not m.is_empty() else null
	return MordorPics.item_icon(String(r["id"]), Game.id_level(String(r["id"])) < 2)


func pad_actions(_tab: String, _r: Dictionary) -> Array:
	return []

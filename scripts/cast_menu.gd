class_name CastMenu
extends CenterContainer
## The Cast/Use menu in the dungeon: all the party's spells, potions and items with a spell
## (everything the party can cast or use). Made for the controller (X opens, D-pad selects, A casts,
## B closes), but also works with the mouse (double-click) and keyboard (Enter/Esc).
## In combat the spell goes at the selected monster group (LT changes group).

var on_pick: Callable
var entries: Array = []
var list: ItemList


static func open(parent: Control, pick: Callable) -> CastMenu:
	var m := CastMenu.new()
	m.on_pick = pick
	parent.add_child(m)
	return m


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if UI.pad_ui:
		_build_pad()
		return
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.3)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			queue_free())
	add_child(shade)
	var win := UI.window("Cast Spell / Use Item")
	add_child(win)
	var body := UI.vbox(8)
	UI.window_body(win).add_child(body)
	list = ItemList.new()
	list.custom_minimum_size = Vector2(560, 380)
	list.focus_mode = Control.FOCUS_ALL
	list.add_theme_font_size_override("font_size", 17)
	body.add_child(list)
	entries = Game.all_actions()
	for e in entries:
		var icon: Texture2D = null
		if String(e["kind"]) != "spell" and Display.item_icons():
			icon = MordorPics.item_icon(String(e["id"]))
		elif String(e["kind"]) == "spell" and Display.modern:
			icon = MordorPics.spell_icon(String(e["id"]))
		list.add_item(String(e["label"]), icon)
	if entries.is_empty():
		list.add_item(Lang.t("Ingen besværgelser eller eliksirer."))
	list.fixed_icon_size = Vector2i(24, 24)
	list.item_activated.connect(_pick)
	var hint := UI.label("A / Enter / double-click: cast     B / Esc: close", 13, UI.DIM)
	body.add_child(hint)
	# Buttons for mouse and fingers (on a phone there is neither Esc nor double-click to use).
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	body.add_child(row)
	var cast := UI.button("Cast / Use", func():
		var sel := list.get_selected_items()
		if not sel.is_empty():
			_pick(int(sel[0])))
	cast.custom_minimum_size = Vector2(140, 44)
	cast.disabled = entries.is_empty()
	row.add_child(cast)
	var close := UI.button("Close", queue_free)
	close.custom_minimum_size = Vector2(140, 44)
	row.add_child(close)
	if not entries.is_empty():
		list.select(0)
	list.grab_focus()


func _pick(i: int) -> void:
	if i < 0 or i >= entries.size():
		return
	var e: Dictionary = entries[i]
	queue_free()
	if on_pick.is_valid():
		on_pick.call(e)


func _input(event: InputEvent) -> void:
	if pad != null:
		return   # PadBuilding styrer A/B/D-pad
	var jb := event as InputEventJoypadButton
	var k := event as InputEventKey
	if (jb != null and jb.pressed and jb.button_index in [JOY_BUTTON_B, JOY_BUTTON_X]) \
			or (k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		queue_free()
	elif jb != null and jb.pressed and jb.button_index == JOY_BUTTON_A:
		get_viewport().set_input_as_handled()
		var sel := list.get_selected_items()
		if not sel.is_empty():
			_pick(int(sel[0]))


# --- Controller (UI.pad_ui): same style as the buildings and the character sheet ----------------

var pad: PadBuilding


func _build_pad() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.custom_minimum_size = get_viewport().get_visible_rect().size
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.set_meta("pad_hidden", true)
	add_child(shade)
	entries = Game.all_actions()
	pad = PadBuilding.new()
	var vs := get_viewport().get_visible_rect().size
	pad.custom_minimum_size = Vector2(minf(vs.x * 0.86, 1240.0), vs.y * 0.74)
	offset_bottom = -vs.y * 0.17   # above the party strip
	add_child(pad)
	pad.setup(self, "Cast Spell / Use Item", "")


func pad_gold() -> bool:
	return false


func pad_no_chars() -> void:
	pass


func pad_no_alpha() -> void:
	pass


func pad_back() -> bool:
	queue_free()
	return true


func pad_back_text() -> String:
	return "Close"


func pad_tabs() -> Array:
	var out := []
	var has_sp := false
	var has_it := false
	for e in entries:
		if String(e["kind"]) == "spell":
			has_sp = true
		else:
			has_it = true
	if has_sp:
		out.append(["spells", Lang.t("Besværgelser")])
	if has_it:
		out.append(["items", Lang.t("Eliksirer og ting")])
	if out.is_empty():
		out.append(["spells", Lang.t("Besværgelser")])
	return out


func pad_rows(tab: String) -> Array:
	var out := []
	for i in entries.size():
		var e: Dictionary = entries[i]
		var sp := String(e["kind"]) == "spell"
		if sp != (tab == "spells"):
			continue
		var r := {"text": String(e["label"]), "key": "%s:%s:%d" % [e["kind"], e["id"], int(e["m"])], "i": i}
		if sp and MordorPics.has_spell_icons():
			r["icon_fn"] = MordorPics.spell_icon.bind(String(e["id"]))
		elif not sp and Display.item_icons():
			r["icon_fn"] = MordorPics.item_icon.bind(String(e["id"]))
		out.append(r)
	return out


func pad_message() -> String:
	return Lang.t("Ingen besværgelser eller eliksirer.") if entries.is_empty() else ""


func pad_detail(_tab: String, r: Dictionary) -> Variant:
	if r.is_empty():
		return ""
	var e: Dictionary = entries[int(r["i"])]
	if String(e["kind"]) == "spell":
		var c: Dictionary = Game.party[int(e["m"])]
		return PadSheet._spell_detail(c, String(e["id"]))
	return PadBuilding.item_card(String(e["id"]))


func pad_actions(_tab: String, r: Dictionary) -> Array:
	if r.is_empty():
		return []
	var i := int(r["i"])
	return [["A", "Cast" if String(entries[i]["kind"]) == "spell" else "Use", _pick.bind(i)]]

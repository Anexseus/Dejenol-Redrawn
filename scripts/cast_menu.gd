class_name CastMenu
extends CenterContainer
## Cast/Use-menuen i dybet: alle gruppens besværgelser, eliksirer og ting med en besværgelse
## (alt, hvad gruppen kan kaste eller bruge). Lavet til controller (X åbner, D-pad vælger, A kaster,
## B lukker), men virker også med mus (dobbeltklik) og tastatur (Enter/Esc).
## I kamp går besværgelsen mod den valgte monstergruppe (LT skifter gruppe).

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
		list.add_item(String(e["label"]), icon)
	if entries.is_empty():
		list.add_item(Lang.t("Ingen besværgelser eller eliksirer."))
	list.fixed_icon_size = Vector2i(24, 24)
	list.item_activated.connect(_pick)
	var hint := UI.label("A / Enter / double-click: cast     B / Esc: close", 13, UI.DIM)
	body.add_child(hint)
	# Knapper til mus og fingre (på telefonen er der hverken Esc eller dobbeltklik at gå til).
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

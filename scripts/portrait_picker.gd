class_name PortraitPicker
extends CenterContainer
## Oversigt over portrætterne, så man kan vælge direkte i stedet for at bladre.
## Viser først figurens egen race og køn; knapperne forneden skifter til hele racen eller alle.
## Klik (eller Enter / A på controller) vælger; Esc / B lukker uden at ændre noget.

## To racer (12 portrætter) pr. række, når alle vises.
const COLS := 12

var current := 1
var on_pick: Callable
## Filtrene: racens nøgle ("human" ...) og køn ("f"/"m"); "" = alle.
var race := ""
var gender := ""
## Stilart: "m2", "painted", "sketch" eller "" for alle.
var style := ""
var _buttons: Array = []
var _body: VBoxContainer
var _grid: GridContainer
var _win: Control
var _race_opt: OptionButton
var _sex_opt: OptionButton
var _style_opt: OptionButton


## race_id og sex er figurens (fx "r_dwarf" og "f"), som vælges i dropdownene fra start.
## Uden dem vises alle portrætter.
static func open(parent: Node, cur: int, cb: Callable, race_id: String = "", sex: String = "") -> PortraitPicker:
	var d := PortraitPicker.new()
	d.current = cur
	d.on_pick = cb
	d.race = MordorPics.race_key(race_id) if race_id != "" else ""
	d.gender = sex
	parent.add_child(d)
	return d


func _list() -> Array:
	return MordorPics.filter_portraits(race, gender, style)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var win := UI.window("Choose Portrait")
	_win = win
	add_child(win)
	_body = UI.vbox(8)
	UI.window_body(win).add_child(_body)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(_grid)
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.add_child(row)
	# Race: hver race + All. Køn: Male, Female + All.
	var rl := UI.label("Race", 15)
	row.add_child(rl)
	var ro := OptionButton.new()
	ro.focus_mode = Control.FOCUS_NONE
	ro.custom_minimum_size.x = 140
	ro.add_item("All")
	for k in MordorPics.RACE_KEYS:
		ro.add_item(MordorPics.race_label(k))
	ro.select(MordorPics.RACE_KEYS.find(race) + 1 if race != "" else 0)
	ro.item_selected.connect(func(i: int):
		race = "" if i == 0 else String(MordorPics.RACE_KEYS[i - 1])
		_fill())
	row.add_child(ro)
	# Classic mode med Mordor II: start på alle racer, så Mordor II's portrætter (uden race) ses.
	if MordorPics.m2_mode():
		race = ""
		ro.select(0)
	row.add_child(UI.label("Sex", 15))
	var so := OptionButton.new()
	so.focus_mode = Control.FOCUS_NONE
	so.custom_minimum_size.x = 110
	for it in ["All", "Male", "Female"]:
		so.add_item(it)
	so.select(["", "m", "f"].find(gender) if gender in ["", "m", "f"] else 0)
	so.item_selected.connect(func(i: int):
		gender = ["", "m", "f"][i]
		_fill())
	row.add_child(so)
	# Stil: Painted/Sketch (eller Mordor II/Sketch i classic mode) + All.
	row.add_child(UI.label("Style", 15))
	var sto := OptionButton.new()
	sto.focus_mode = Control.FOCUS_NONE
	sto.custom_minimum_size.x = 120
	var st_keys := [""] + MordorPics.styles()
	for k in st_keys:
		sto.add_item("All" if k == "" else MordorPics.style_label(k))
	sto.select(maxi(0, st_keys.find(style)))
	sto.item_selected.connect(func(i: int):
		style = String(st_keys[i])
		_fill())
	row.add_child(sto)
	_style_opt = sto
	row.add_child(UI.button("None", _pick.bind(MordorPics.NO_PORTRAIT), 90))
	row.add_child(UI.button("Cancel", close, 120))
	_race_opt = ro
	_sex_opt = so
	_fill()


func _fill() -> void:
	for b in _buttons:
		(b as Node).queue_free()
	_buttons.clear()
	var lst := _list()
	var cols := clampi(lst.size(), 1, COLS)
	_grid.columns = cols
	var rows := ceili(float(lst.size()) / cols)
	var vp := get_viewport().get_visible_rect().size
	# Billedstørrelse efter vinduet, så alle rækker altid kan ses. Få billeder vises store.
	var cell := int(clampf(minf((vp.x - 120.0) / cols, (vp.y - 220.0) / rows) - 8.0, 40.0, 160.0))
	var focus := 0
	for n in lst:
		var b := Button.new()
		b.custom_minimum_size = Vector2(cell, cell)
		b.icon = MordorPics.portrait(n)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = MordorPics.portrait_name(n)
		b.toggle_mode = true
		b.button_pressed = n == current
		if n == current:
			focus = _buttons.size()
		b.pressed.connect(_pick.bind(n))
		_grid.add_child(b)
		_buttons.append(b)
	if not _buttons.is_empty():
		(_buttons[focus] as Button).grab_focus.call_deferred()
	# Vinduet krymper/vokser med indholdet.
	_win.reset_size.call_deferred()


## Numrene på de viste portrætter (til tests).
func _buttons_n() -> Array:
	return _list()


func _pick(n: int) -> void:
	if on_pick.is_valid():
		on_pick.call(n)
	close()


func close() -> void:
	queue_free()


func _input(event: InputEvent) -> void:
	var jb := event as InputEventJoypadButton
	if jb != null and jb.pressed and jb.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
		get_viewport().set_input_as_handled()
		close()
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

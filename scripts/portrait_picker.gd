class_name PortraitPicker
extends CenterContainer
## Oversigt over portrætterne, så man kan vælge direkte i stedet for at bladre.
## Viser først figurens egen race og køn; knapperne forneden skifter til hele racen eller alle.
## Klik (eller Enter / A på controller) vælger; Esc / B lukker uden at ændre noget.

## To racer (12 portrætter) pr. række, når alle vises.
const COLS := 12
enum Show { RACE_SEX, RACE, ALL }

var current := 1
var on_pick: Callable
var race := ""
var gender := ""
var show := Show.ALL
var _buttons: Array = []
var _body: VBoxContainer
var _grid: GridContainer
var _win: Control


## race og gender er figurens (fx "r_dwarf" og "f"). Uden dem vises alle portrætter.
static func open(parent: Node, cur: int, cb: Callable, race_id: String = "", sex: String = "") -> PortraitPicker:
	var d := PortraitPicker.new()
	d.current = cur
	d.on_pick = cb
	d.race = race_id
	d.gender = sex
	d.show = Show.RACE_SEX if race_id != "" and sex != "" else Show.ALL
	parent.add_child(d)
	return d


func _list() -> Array:
	match show:
		Show.RACE_SEX:
			return MordorPics.race_portraits(race, gender)
		Show.RACE:
			return MordorPics.race_portraits(race)
	return MordorPics.portrait_list()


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
	if race != "":
		if gender != "":
			row.add_child(UI.button("My Race & Sex", _set_show.bind(Show.RACE_SEX), 130))
		row.add_child(UI.button("My Race", _set_show.bind(Show.RACE), 110))
	row.add_child(UI.button("All", _set_show.bind(Show.ALL), 90))
	row.add_child(UI.button("Cancel", close, 120))
	_fill()


func _set_show(s: Show) -> void:
	show = s
	_fill()


func _fill() -> void:
	for b in _buttons:
		(b as Node).queue_free()
	_buttons.clear()
	var lst := _list()
	var cols := mini(COLS, lst.size())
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

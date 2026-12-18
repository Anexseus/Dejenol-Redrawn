class_name PortraitPicker
extends CenterContainer
## Oversigt over alle portrætter på én gang, så man kan vælge direkte i stedet for at bladre.
## Klik (eller Enter / A på controller) vælger; Esc / B lukker uden at ændre noget.

const COLS := 8

var current := 1
var on_pick: Callable
var _buttons: Array = []


static func open(parent: Node, cur: int, cb: Callable) -> PortraitPicker:
	var d := PortraitPicker.new()
	d.current = clampi(cur, 1, MordorPics.PORTRAITS)
	d.on_pick = cb
	parent.add_child(d)
	return d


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
	add_child(win)
	var vp := get_viewport().get_visible_rect().size
	# Billedstørrelse efter vinduet, så alle 3 rækker altid kan ses.
	var cell := int(clampf(minf((vp.x - 120.0) / COLS, (vp.y - 200.0) / 3.0) - 8.0, 56.0, 120.0))
	var body := UI.vbox(8)
	UI.window_body(win).add_child(body)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	body.add_child(grid)
	for n in range(1, MordorPics.PORTRAITS + 1):
		var b := Button.new()
		b.custom_minimum_size = Vector2(cell, cell)
		b.icon = MordorPics.portrait(n)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = "Portrait %d" % n
		b.toggle_mode = true
		b.button_pressed = n == current
		b.pressed.connect(_pick.bind(n))
		grid.add_child(b)
		_buttons.append(b)
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	row.add_child(UI.button("Cancel", close, 120))
	(_buttons[current - 1] as Button).grab_focus.call_deferred()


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

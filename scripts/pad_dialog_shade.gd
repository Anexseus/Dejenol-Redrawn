class_name PadDialogShade
extends CanvasLayer
## Controller: belongs to a small Yes/No or message window (PadHud.style_dialog). Dims everything
## behind the window and takes A/B from the controller, also when the window has lost focus (for example after a
## click outside the game), so you are never locked to the mouse.

var dlg: AcceptDialog
var _last := ""


static func attach(d: AcceptDialog) -> void:
	var s := PadDialogShade.new()
	s.dlg = d
	s.layer = 90
	var cr := ColorRect.new()
	cr.color = Color(0, 0, 0, 0.55)
	cr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(cr)
	d.add_sibling.call_deferred(s)
	d.window_input.connect(s._on_event)
	d.visibility_changed.connect(func():
		if is_instance_valid(s) and is_instance_valid(d):
			s.visible = d.visible)
	d.tree_exiting.connect(func():
		if is_instance_valid(s):
			s.queue_free())


func _input(event: InputEvent) -> void:
	if _on_event(event):
		get_viewport().set_input_as_handled()


## A = OK, B = Cancel (or OK if the window only has one button). true = used.
func _on_event(event: InputEvent) -> bool:
	var jb := event as InputEventJoypadButton
	if jb == null or not jb.pressed or not is_instance_valid(dlg) or not dlg.visible:
		return false
	# The same press can come both through the window and through the game: only once per frame and button.
	var key := "%d:%d" % [Engine.get_process_frames(), jb.button_index]
	if key == _last:
		return true
	_last = key
	match jb.button_index:
		JOY_BUTTON_A:
			if dlg.has_meta("pad_simple"):
				dlg.get_ok_button().pressed.emit()
				return true
		JOY_BUTTON_B:
			if dlg is ConfirmationDialog:
				(dlg as ConfirmationDialog).get_cancel_button().pressed.emit()
			else:
				var c := _cancel_button()
				if c != null:
					c.pressed.emit()
				elif dlg.has_meta("pad_simple"):
					dlg.get_ok_button().pressed.emit()
				else:
					dlg.hide()
					dlg.canceled.emit()
			return true
	return false


func _cancel_button() -> Button:
	for b in dlg.get_ok_button().get_parent().get_children():
		if b is Button and b != dlg.get_ok_button() and b.visible:
			return b
	return null

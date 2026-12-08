extends Control
## Kept responsive while the reported game screen is frozen in place.
signal dismiss

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed(&"ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_START):
		get_viewport().set_input_as_handled()
		dismiss.emit()

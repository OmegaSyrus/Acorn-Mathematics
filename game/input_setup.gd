## Registers the input actions in code so they are easy to read and port.
## Touch is handled per screen; these are the keyboard actions, and the
## controller buttons the screens read themselves. A gamepad's A, d-pad,
## left stick and Start drive game/pad_cursor.gd instead (a hand that taps),
## so they are not bound to pick or move here, or a press would count twice.
extends RefCounted

const BuildInfo := preload("res://logic/core/build_info.gd")

const DEADZONE := 0.5


static func register() -> void:
	_action("pick", [], [KEY_SPACE, KEY_ENTER])
	_action("back", [JOY_BUTTON_B], [KEY_ESCAPE, KEY_BACKSPACE])
	_action("repeat", [JOY_BUTTON_Y], [KEY_R])
	if BuildInfo.test_tools():
		_action("debug", [JOY_BUTTON_BACK], [KEY_F1])
	_action("fullscreen", [], [KEY_F11])
	_action("move_left", [], [KEY_LEFT, KEY_A])
	_action("move_right", [], [KEY_RIGHT, KEY_D])
	_action("move_up", [], [KEY_UP, KEY_W])
	_action("move_down", [], [KEY_DOWN, KEY_S])


static func _action(name: StringName, buttons: Array, keys: Array, axis := -1, axis_dir := 0.0) -> void:
	if InputMap.has_action(name):
		InputMap.erase_action(name)
	InputMap.add_action(name, DEADZONE)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(name, e)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(name, e)
	if axis >= 0:
		var e := InputEventJoypadMotion.new()
		e.axis = axis
		e.axis_value = axis_dir
		InputMap.action_add_event(name, e)

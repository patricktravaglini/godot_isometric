extends Node

enum InputDevice { GAMEPAD, KEYBOARD_MOUSE }

signal input_device_changed(device: InputDevice)

var current_device: InputDevice = InputDevice.GAMEPAD


func _ready() -> void:
	_register_actions()


func _input(event: InputEvent) -> void:
	var new_device: InputDevice = current_device
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event
		if jb.pressed:
			new_device = InputDevice.GAMEPAD
	elif event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event
		if absf(jm.axis_value) > 0.25:
			new_device = InputDevice.GAMEPAD
	elif event is InputEventKey:
		var ek: InputEventKey = event
		if ek.pressed:
			new_device = InputDevice.KEYBOARD_MOUSE
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed:
			new_device = InputDevice.KEYBOARD_MOUSE
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if mm.relative.length() > 4.0:
			new_device = InputDevice.KEYBOARD_MOUSE

	if new_device != current_device:
		current_device = new_device
		input_device_changed.emit(current_device)


func _register_actions() -> void:
	_ensure_action("move_left", 0.2, [
		_make_key_event(KEY_A),
		_make_joy_axis_event(JOY_AXIS_LEFT_X, -1.0),
	])
	_ensure_action("move_right", 0.2, [
		_make_key_event(KEY_D),
		_make_joy_axis_event(JOY_AXIS_LEFT_X, 1.0),
	])
	_ensure_action("move_up", 0.2, [
		_make_key_event(KEY_W),
		_make_joy_axis_event(JOY_AXIS_LEFT_Y, -1.0),
	])
	_ensure_action("move_down", 0.2, [
		_make_key_event(KEY_S),
		_make_joy_axis_event(JOY_AXIS_LEFT_Y, 1.0),
	])

	_ensure_action("aim_left", 0.18, [
		_make_joy_axis_event(JOY_AXIS_RIGHT_X, -1.0),
	])
	_ensure_action("aim_right", 0.18, [
		_make_joy_axis_event(JOY_AXIS_RIGHT_X, 1.0),
	])
	_ensure_action("aim_up", 0.18, [
		_make_joy_axis_event(JOY_AXIS_RIGHT_Y, -1.0),
	])
	_ensure_action("aim_down", 0.18, [
		_make_joy_axis_event(JOY_AXIS_RIGHT_Y, 1.0),
	])

	_ensure_action("dodge_sprint", 0.2, [
		_make_key_event(KEY_SHIFT),
		_make_joy_button_event(JOY_BUTTON_B),
	])
	_ensure_action("jump", 0.2, [
		_make_key_event(KEY_SPACE),
		_make_joy_button_event(JOY_BUTTON_A),
	])
	_ensure_action("attack_light", 0.2, [
		_make_mouse_button_event(MOUSE_BUTTON_LEFT),
		_make_joy_button_event(JOY_BUTTON_RIGHT_SHOULDER),
	])
	_ensure_action("attack_heavy", 0.3, [
		_make_mouse_button_event(MOUSE_BUTTON_RIGHT),
		_make_joy_axis_event(JOY_AXIS_TRIGGER_RIGHT, 1.0),
	])
	_ensure_action("block", 0.2, [
		_make_key_event(KEY_Q),
		_make_joy_button_event(JOY_BUTTON_LEFT_SHOULDER),
	])
	_ensure_action("parry", 0.3, [
		_make_key_event(KEY_F),
		_make_joy_axis_event(JOY_AXIS_TRIGGER_LEFT, 1.0),
	])
	_ensure_action("use_item", 0.2, [
		_make_key_event(KEY_R),
		_make_joy_button_event(JOY_BUTTON_X),
	])
	_ensure_action("toggle_two_hand", 0.2, [
		_make_key_event(KEY_T),
		_make_joy_button_event(JOY_BUTTON_Y),
	])
	_ensure_action("interact", 0.2, [
		_make_key_event(KEY_E),
		_make_joy_button_event(JOY_BUTTON_Y),
	])

	# D-Pad Quick-Slots (Dark Souls style).
	_ensure_action("slot_left", 0.2, [
		_make_key_event(KEY_1),
		_make_joy_button_event(JOY_BUTTON_DPAD_LEFT),
	])
	_ensure_action("slot_right", 0.2, [
		_make_key_event(KEY_2),
		_make_joy_button_event(JOY_BUTTON_DPAD_RIGHT),
	])
	_ensure_action("slot_down", 0.2, [
		_make_key_event(KEY_3),
		_make_joy_button_event(JOY_BUTTON_DPAD_DOWN),
	])
	_ensure_action("slot_up", 0.2, [
		_make_key_event(KEY_4),
		_make_joy_button_event(JOY_BUTTON_DPAD_UP),
	])

	_ensure_action("toggle_inventory", 0.2, [
		_make_key_event(KEY_I),
		_make_key_event(KEY_TAB),
		_make_joy_button_event(JOY_BUTTON_START),
	])
	_ensure_action("lock_on", 0.2, [
		_make_key_event(KEY_V),
		_make_joy_button_event(JOY_BUTTON_RIGHT_STICK),
	])
	_ensure_action("toggle_camera_mode", 0.2, [
		_make_key_event(KEY_F1),
		_make_joy_button_event(JOY_BUTTON_BACK),
	])
	_ensure_action("toggle_dummy_hazard", 0.2, [
		_make_key_event(KEY_F2),
		_make_joy_button_event(JOY_BUTTON_LEFT_STICK),
	])
	_ensure_action("toggle_debug_overlay", 0.2, [
		_make_key_event(KEY_F3),
	])
	_ensure_action("cycle_visual_style", 0.2, [
		_make_key_event(KEY_F4),
	])

	# Guarantee controller navigation in dialogue / shop / bonfire / inventory menus.
	_ensure_action("ui_accept", 0.2, [
		_make_joy_button_event(JOY_BUTTON_A),
	])
	_ensure_action("ui_cancel", 0.2, [
		_make_joy_button_event(JOY_BUTTON_B),
	])


func _ensure_action(action_name: StringName, deadzone: float, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	else:
		InputMap.action_set_deadzone(action_name, deadzone)

	for ev: InputEvent in events:
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _make_key_event(keycode: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = keycode
	return ev


func _make_mouse_button_event(button_index: MouseButton) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = button_index
	return ev


func _make_joy_button_event(button_index: JoyButton) -> InputEventJoypadButton:
	var ev: InputEventJoypadButton = InputEventJoypadButton.new()
	ev.button_index = button_index
	return ev


func _make_joy_axis_event(axis: JoyAxis, axis_value: float) -> InputEventJoypadMotion:
	var ev: InputEventJoypadMotion = InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = axis_value
	return ev

class_name InputActions
extends RefCounted
## Input actions are registered in code (not project.godot) so they are easy to
## read, review and change in one place. Touch controls call the same actions,
## so keyboard and gamepad work for desktop testing and switch access.

const BINDINGS := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"act": [KEY_SPACE, KEY_ENTER, KEY_Z],
	"block": [KEY_X, KEY_SHIFT],
	"pause": [KEY_ESCAPE, KEY_P],
}

const PAD_BUTTONS := {
	"act": [JOY_BUTTON_A],
	"block": [JOY_BUTTON_B],
	"pause": [JOY_BUTTON_START],
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"move_up": [JOY_BUTTON_DPAD_UP],
	"move_down": [JOY_BUTTON_DPAD_DOWN],
}


static func register() -> void:
	for action: String in BINDINGS.keys():
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for keycode in BINDINGS[action]:
			var key := InputEventKey.new()
			key.physical_keycode = keycode
			InputMap.action_add_event(action, key)
		for button in PAD_BUTTONS.get(action, []):
			var joy := InputEventJoypadButton.new()
			joy.button_index = button
			InputMap.action_add_event(action, joy)


## Movement vector from keyboard / d-pad (touch pads add their own vector).
static func move_vector() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")

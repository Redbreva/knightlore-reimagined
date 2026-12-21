class_name KlGamepad
extends RefCounted
## Game controller bindings (Xbox, PlayStation and other SDL-mapped pads), and the movement
## mapping shared by the controller and the arrow keys.
##
## Movement is worked out in screen space: pushing the stick along a wall as it is drawn walks
## along that wall. Any roughly diagonal push snaps to the nearest wall direction, and each
## D-pad direction or arrow key walks along one wall (up = up-right, then clockwise), so
## doorways and pushable blocks line up without holding two keys. W A S D stays screen-relative.

const STICK_DEADZONE: float = 0.3
const TRIGGER_DEADZONE: float = 0.4
## Half-width, in floor degrees, of the band around each wall direction that snaps to it.
const WALL_SNAP_DEG: float = 20.0

const _BUTTONS: Dictionary = {
	"ui_accept": [JOY_BUTTON_A],  # Godot binds only the keyboard to this by default
	"jump": [JOY_BUTTON_A],
	"interact": [JOY_BUTTON_X],
	"grab_pull": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER],
	"pad_dpad_left": [JOY_BUTTON_DPAD_LEFT],
	"pad_dpad_right": [JOY_BUTTON_DPAD_RIGHT],
	"pad_dpad_up": [JOY_BUTTON_DPAD_UP],
	"pad_dpad_down": [JOY_BUTTON_DPAD_DOWN],
}

const _KEYS: Dictionary = {
	"arrow_left": KEY_LEFT,
	"arrow_right": KEY_RIGHT,
	"arrow_up": KEY_UP,
	"arrow_down": KEY_DOWN,
}

const _AXES: Dictionary = {
	"pad_stick_left": [[JOY_AXIS_LEFT_X, -1.0]],
	"pad_stick_right": [[JOY_AXIS_LEFT_X, 1.0]],
	"pad_stick_up": [[JOY_AXIS_LEFT_Y, -1.0]],
	"pad_stick_down": [[JOY_AXIS_LEFT_Y, 1.0]],
	"grab_pull": [[JOY_AXIS_TRIGGER_LEFT, 1.0], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
}

static var _actions_ready: bool = false
## "playstation" or "xbox" shows those prompts whatever is connected, for tests and screenshots.
static var prompt_style: String = ""


## Adds the controller bindings to the input map (once), alongside the keyboard ones.
static func ensure_actions() -> void:
	if _actions_ready:
		return
	_actions_ready = true
	for action: String in _BUTTONS:
		_ensure_action(action)
		for button: int in (_BUTTONS[action] as Array):
			var ev := InputEventJoypadButton.new()
			ev.device = -1
			ev.button_index = button as JoyButton
			InputMap.action_add_event(action, ev)
	for action: String in _KEYS:
		_ensure_action(action)
		var key := InputEventKey.new()
		key.physical_keycode = _KEYS[action] as Key
		InputMap.action_add_event(action, key)
	for action: String in _AXES:
		_ensure_action(action)
		for pair: Array in (_AXES[action] as Array):
			var ev := InputEventJoypadMotion.new()
			ev.device = -1
			ev.axis = int(pair[0]) as JoyAxis
			ev.axis_value = float(pair[1])
			InputMap.action_add_event(action, ev)


static func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, TRIGGER_DEADZONE if action == "grab_pull" else 0.2)


## The keyboard's movement as a PlayerController input vector (y down), or zero.
static func get_keyboard_vector(rotational: bool) -> Vector2:
	ensure_actions()
	if not rotational:
		var arrows: Vector2 = Input.get_vector("arrow_left", "arrow_right", "arrow_up", "arrow_down")
		if arrows != Vector2.ZERO:
			return dpad_to_input(arrows)
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


## The controller's movement as a PlayerController input vector (y down), or zero.
static func get_move_vector(rotational: bool, camera_pitch_deg: float) -> Vector2:
	ensure_actions()
	var dpad: Vector2 = Input.get_vector("pad_dpad_left", "pad_dpad_right", "pad_dpad_up", "pad_dpad_down")
	var stick: Vector2 = Input.get_vector("pad_stick_left", "pad_stick_right", "pad_stick_up", "pad_stick_down", STICK_DEADZONE)
	if rotational:
		return dpad if dpad != Vector2.ZERO else stick
	if dpad != Vector2.ZERO:
		return dpad_to_input(dpad)
	return stick_to_input(stick, camera_pitch_deg)


## Turns a D-pad or arrow key direction 45 degrees clockwise, so a single press walks along a wall.
static func dpad_to_input(dpad: Vector2) -> Vector2:
	return dpad.rotated(PI / 4.0)


## Undoes the camera's vertical foreshortening, then snaps to a wall direction when close to one.
static func stick_to_input(stick: Vector2, camera_pitch_deg: float) -> Vector2:
	if stick == Vector2.ZERO:
		return Vector2.ZERO
	var squash: float = maxf(0.2, sin(deg_to_rad(absf(camera_pitch_deg))))
	var angle: float = Vector2(stick.x, stick.y / squash).angle()
	var wall: float = (floorf(angle / (PI / 2.0)) + 0.5) * (PI / 2.0)
	if absf(angle_difference(angle, wall)) <= deg_to_rad(WALL_SNAP_DEG):
		angle = wall
	return Vector2.from_angle(angle)


static func is_playstation_name(joy_name: String) -> bool:
	var n: String = joy_name.to_lower()
	for tag: String in ["dualsense", "dualshock", "playstation", "ps3", "ps4", "ps5", "sony"]:
		if n.contains(tag):
			return true
	return false


static func uses_playstation_names() -> bool:
	if not prompt_style.is_empty():
		return prompt_style == "playstation"
	for device: int in Input.get_connected_joypads():
		if is_playstation_name(Input.get_joy_name(device)):
			return true
	return false


## How a button is marked on the connected controller: ✕ ○ □ △ on PlayStation, a letter on others.
static func button_name(button: JoyButton) -> String:
	var ps: bool = uses_playstation_names()
	match button:
		JOY_BUTTON_A:
			return "✕" if ps else "A"
		JOY_BUTTON_B:
			return "○" if ps else "B"
		JOY_BUTTON_X:
			return "□" if ps else "X"
		JOY_BUTTON_Y:
			return "△" if ps else "Y"
		JOY_BUTTON_START:
			return "Options" if ps else "Menu"
		JOY_BUTTON_BACK:
			return "Create" if ps else "View"
	return ""


## The same for an on-screen prompt: a shape stands alone, a letter or word goes in brackets.
static func button_prompt(button: JoyButton) -> String:
	var shown: String = button_name(button)
	return shown if shown.is_empty() or is_shape(shown) else "[%s]" % shown


static func is_shape(text: String) -> bool:
	return text in ["✕", "○", "□", "△"]

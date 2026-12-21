class_name KlGamepadDirector
extends Node
## Controller shortcuts and menu navigation. Watches which device was used last, keeps a button
## focused in whichever menu is on top, and turns controller buttons into menu actions.
## Moving, jumping, picking up and pulling are ordinary input actions (see KlGamepad).

signal device_changed(using_gamepad: bool)
signal pause_pressed()
signal map_pressed()
signal hint_pressed()
signal play_again_pressed()
## Load Game, on the game over screen.
signal load_pressed()
## The controller in use was unplugged or ran flat during play.
signal connection_lost()

const NAV_THRESHOLD: float = 0.55
const SCROLL_STEP: int = 70

## Returns the topmost open menu, or null during play.
var get_active_menu: Callable
## Returns true while the victory or game over screen is up.
var is_run_over: Callable

var using_gamepad: bool = false

var _last_menu: Node = null
var _remembered_focus: Dictionary = {}
var _stick_dir: Vector2i = Vector2i.ZERO


func _init() -> void:
	name = "KlGamepadDirector"
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	KlGamepad.ensure_actions()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _process(_delta: float) -> void:
	var menu: Node = _active_menu()
	if menu == _last_menu:
		return
	remember_focus(_last_menu)
	_last_menu = menu
	if using_gamepad and menu != null:
		_focus_menu(menu)


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			_set_using_gamepad(false)
		return
	if event is InputEventJoypadButton:
		if event.is_pressed():
			_set_using_gamepad(true)
			if _handle_button((event as InputEventJoypadButton).button_index):
				get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		_handle_motion(event as InputEventJoypadMotion)


func _handle_button(button: JoyButton) -> bool:
	var menu: Node = _active_menu()
	if menu == null:
		return _handle_play_button(button)
	if menu is KnightLoreMainMenu:
		var main_menu := menu as KnightLoreMainMenu
		if main_menu.is_splash_active():
			main_menu.dismiss_splash()
			if not main_menu.is_splash_active():
				_focus_menu(menu)
			return true
		if button == JOY_BUTTON_START:
			main_menu.start_game()
			return true
	elif button == JOY_BUTTON_B or button == JOY_BUTTON_START:
		_close_menu(menu)
		return true
	elif button == JOY_BUTTON_BACK and menu is KnightLoreMapDialog:
		_close_menu(menu)
		return true
	elif button == JOY_BUTTON_Y and menu is KnightLoreHintDialog:
		_close_menu(menu)
		return true

	var dir := Vector2i.ZERO
	match button:
		JOY_BUTTON_DPAD_LEFT:
			dir = Vector2i.LEFT
		JOY_BUTTON_DPAD_RIGHT:
			dir = Vector2i.RIGHT
		JOY_BUTTON_DPAD_UP:
			dir = Vector2i.UP
		JOY_BUTTON_DPAD_DOWN:
			dir = Vector2i.DOWN
	if dir != Vector2i.ZERO:
		return _navigate(menu, dir)
	if menu is KnightLoreMapDialog and (button == JOY_BUTTON_A or button == JOY_BUTTON_Y):
		(menu as KnightLoreMapDialog).request_hint_for_selection()
		return true
	if button == JOY_BUTTON_A and not _has_focus_in(menu):
		_focus_menu(menu)
		return true
	return false


func _handle_play_button(button: JoyButton) -> bool:
	if is_run_over.is_valid() and bool(is_run_over.call()):
		if button == JOY_BUTTON_A:
			play_again_pressed.emit()
			return true
		if button == JOY_BUTTON_Y:
			load_pressed.emit()
			return true
		if button != JOY_BUTTON_START:
			return false
	match button:
		JOY_BUTTON_START:
			pause_pressed.emit()
			return true
		JOY_BUTTON_BACK:
			map_pressed.emit()
			return true
		JOY_BUTTON_Y:
			hint_pressed.emit()
			return true
	return false


func _handle_motion(event: InputEventJoypadMotion) -> void:
	if event.axis != JOY_AXIS_LEFT_X and event.axis != JOY_AXIS_LEFT_Y:
		return
	var horizontal: bool = event.axis == JOY_AXIS_LEFT_X
	var step: int = 0
	if absf(event.axis_value) >= NAV_THRESHOLD:
		step = int(signf(event.axis_value))
		_set_using_gamepad(true)
	var before: int = _stick_dir.x if horizontal else _stick_dir.y
	if horizontal:
		_stick_dir.x = step
	else:
		_stick_dir.y = step
	var menu: Node = _active_menu()
	if menu == null or step == 0 or step == before:
		return
	if menu is KnightLoreMainMenu and (menu as KnightLoreMainMenu).is_splash_active():
		return
	if _navigate(menu, Vector2i(step, 0) if horizontal else Vector2i(0, step)):
		get_viewport().set_input_as_handled()


## Handles a direction inside a menu. False leaves it to Godot's own focus navigation.
func _navigate(menu: Node, dir: Vector2i) -> bool:
	if menu is KnightLoreMapDialog:
		(menu as KnightLoreMapDialog).move_selection(dir)
		return true
	if dir.y != 0:
		var scrolls: Array[Node] = menu.find_children("*", "ScrollContainer", true, false)
		if not scrolls.is_empty():
			(scrolls[0] as ScrollContainer).scroll_vertical += dir.y * SCROLL_STEP
			return true
	if not _has_focus_in(menu):
		_focus_menu(menu)
		return true
	return false


func _close_menu(menu: Node) -> void:
	if menu is KnightLorePauseMenu:
		pause_pressed.emit()
	elif menu.has_method("close"):
		menu.call("close")


func _active_menu() -> Node:
	return get_active_menu.call() as Node if get_active_menu.is_valid() else null


func _has_focus_in(menu: Node) -> bool:
	var owner_control: Control = get_viewport().gui_get_focus_owner()
	return owner_control != null and menu.is_ancestor_of(owner_control) and owner_control.is_visible_in_tree()


func _focus_menu(menu: Node) -> void:
	if menu is KnightLoreMapDialog:
		return
	if _has_focus_in(menu):
		return
	var remembered: Control = _remembered_focus.get(menu.get_instance_id()) as Control
	if remembered != null and remembered.is_visible_in_tree():
		remembered.grab_focus()
		return
	var preferred: Control = menu.call("get_default_focus") as Control if menu.has_method("get_default_focus") else null
	if preferred != null and preferred.is_visible_in_tree():
		preferred.grab_focus()
		return
	for node: Node in menu.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.disabled and button.focus_mode == Control.FOCUS_ALL:
			button.grab_focus()
			return


## Remembers where the player was in a menu, so closing a dialog returns there.
func remember_focus(menu: Node) -> void:
	if menu != null and _has_focus_in(menu):
		_remembered_focus[menu.get_instance_id()] = get_viewport().gui_get_focus_owner()


func _set_using_gamepad(value: bool) -> void:
	if using_gamepad == value:
		return
	using_gamepad = value
	device_changed.emit(using_gamepad)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected or not using_gamepad:
		return
	_set_using_gamepad(false)
	if _active_menu() == null and not (is_run_over.is_valid() and bool(is_run_over.call())):
		connection_lost.emit()

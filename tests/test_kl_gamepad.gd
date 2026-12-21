extends GutTest
## Controller support: wall-aligned movement, menu navigation, shortcuts and disconnect handling.

const TRUE_ISO_PITCH: float = -35.2644


func _button(index: JoyButton, pressed: bool = true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = index
	ev.pressed = pressed
	return ev


func _make_game() -> Node:
	OS.set_environment("FILMATION_KL_NO_MENU", "")
	OS.set_environment("FILMATION_KL_ROOM", "")
	var game: Node = (load("res://game/knight_lore_game.tscn") as PackedScene).instantiate()
	add_child_autofree(game)
	await wait_process_frames(3)
	return game


func after_each() -> void:
	get_tree().paused = false


func test_actions_are_added_once_with_keyboard_bindings_kept() -> void:
	KlGamepad.ensure_actions()
	KlGamepad.ensure_actions()
	assert_true(InputMap.event_is_action(_button(JOY_BUTTON_A), "jump"))
	assert_true(InputMap.event_is_action(_button(JOY_BUTTON_X), "interact"))
	assert_true(InputMap.event_is_action(_button(JOY_BUTTON_RIGHT_SHOULDER), "grab_pull"))
	assert_eq(InputMap.action_get_events("jump").size(), 2, "Space plus one controller button")


func test_dpad_walks_along_walls() -> void:
	var player := PlayerController.new()
	add_child_autofree(player)
	var expected: Dictionary = {
		Vector2.UP: Vector3(0, 0, -1),
		Vector2.RIGHT: Vector3(1, 0, 0),
		Vector2.DOWN: Vector3(0, 0, 1),
		Vector2.LEFT: Vector3(-1, 0, 0),
	}
	for press: Vector2 in expected:
		var dir: Vector3 = player.compute_move_direction(KlGamepad.dpad_to_input(press))
		assert_almost_eq(dir, expected[press] as Vector3, Vector3.ONE * 0.001, "D-pad %s" % press)


func _press_key(key: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _keyboard_direction(player: PlayerController, keys: Array, rotational: bool = false) -> Vector3:
	for key: Key in keys:
		_press_key(key, true)
	var dir: Vector3 = player.compute_move_direction(KlGamepad.get_keyboard_vector(rotational))
	for key: Key in keys:
		_press_key(key, false)
	return dir


func test_arrow_keys_walk_along_walls_and_wasd_stays_screen_relative() -> void:
	var player := PlayerController.new()
	add_child_autofree(player)
	var tol := Vector3.ONE * 0.001
	assert_almost_eq(_keyboard_direction(player, [KEY_UP]), Vector3(0, 0, -1), tol)
	assert_almost_eq(_keyboard_direction(player, [KEY_RIGHT]), Vector3(1, 0, 0), tol)
	assert_almost_eq(_keyboard_direction(player, [KEY_DOWN]), Vector3(0, 0, 1), tol)
	assert_almost_eq(_keyboard_direction(player, [KEY_LEFT]), Vector3(-1, 0, 0), tol)
	var straight_up := Vector3(-1, 0, -1).normalized()
	assert_almost_eq(_keyboard_direction(player, [KEY_W]), straight_up, tol, "W goes straight up the screen")
	assert_almost_eq(_keyboard_direction(player, [KEY_UP, KEY_LEFT]), straight_up, tol, "Two arrows go straight")


func test_arrow_keys_are_unchanged_in_rotational_mode() -> void:
	_press_key(KEY_UP, true)
	assert_eq(KlGamepad.get_keyboard_vector(true), Vector2.UP)
	_press_key(KEY_UP, false)
	assert_eq(KlGamepad.get_keyboard_vector(true), Vector2.ZERO)


func test_stick_pushed_along_a_drawn_wall_walks_along_it() -> void:
	var player := PlayerController.new()
	add_child_autofree(player)
	# Walls are drawn 30 degrees above horizontal; a sloppy 45 degree push should follow them too.
	for tilt: float in [20.0, 30.0, 45.0]:
		var stick := Vector2.from_angle(-deg_to_rad(tilt))
		var dir: Vector3 = player.compute_move_direction(KlGamepad.stick_to_input(stick, TRUE_ISO_PITCH))
		assert_almost_eq(dir, Vector3(0, 0, -1), Vector3.ONE * 0.001, "Stick at %d degrees" % int(tilt))


func test_stick_straight_across_stays_straight() -> void:
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		assert_almost_eq(KlGamepad.stick_to_input(dir, TRUE_ISO_PITCH), dir, Vector2.ONE * 0.001)
	assert_eq(KlGamepad.stick_to_input(Vector2.ZERO, TRUE_ISO_PITCH), Vector2.ZERO)


func test_playstation_names_are_recognised() -> void:
	assert_true(KlGamepad.is_playstation_name("DualSense Wireless Controller"))
	assert_false(KlGamepad.is_playstation_name("Xbox Series X Controller"))


func test_controller_runs_the_title_menu() -> void:
	var game: Node = await _make_game()
	var pad: KlGamepadDirector = game._gamepad
	assert_true(game.main_menu.is_splash_active())
	pad._input(_button(JOY_BUTTON_A))
	assert_false(game.main_menu.is_splash_active(), "Any button leaves the splash")
	assert_eq(get_viewport().gui_get_focus_owner(), game.main_menu.get_default_focus(), "Start Game is focused first")
	for pressed: bool in [true, false]:
		get_viewport().push_input(_button(JOY_BUTTON_A, pressed))
		await wait_process_frames(2)
	assert_true(game._prologue_dialog.visible, "A activates the focused Start Game button")
	pad._input(_button(JOY_BUTTON_B))
	assert_false(game._prologue_dialog.visible)
	game.main_menu.visible = true
	game._on_open_settings()
	assert_eq(pad._active_menu(), game._settings_dialog)
	pad._input(_button(JOY_BUTTON_B))
	assert_false(game._settings_dialog.visible, "B closes the dialog on top")
	assert_true(game.main_menu.visible)


func test_playstation_prompts_use_the_button_shapes() -> void:
	var game: Node = await _make_game()
	KlGamepad.prompt_style = "playstation"
	game._on_gamepad_device_changed(true)
	assert_eq(game._side_buttons._shapes[&"hint"].text, "△")
	assert_eq(game._side_buttons._shapes[&"pick_up_drop"].text, "□")
	assert_string_ends_with(game._side_buttons.get_button(&"map").text, "\n[Create]")
	assert_eq(game.hud._end_prompt.text, "Press ✕ to Play Again")
	KlGamepad.prompt_style = "xbox"
	game._on_gamepad_device_changed(true)
	assert_eq(game.hud._end_prompt.text, "Press [A] to Play Again")
	assert_eq(game._side_buttons._shapes[&"hint"].text, "")
	assert_string_ends_with(game._side_buttons.get_button(&"hint").text, "\n[Y]")
	KlGamepad.prompt_style = ""
	var symbols: Font = (load("res://assets/ui/Metamorphous-Regular.ttf") as FontFile).fallbacks[0]
	for shape: String in ["✕", "○", "□", "△"]:
		assert_true(symbols.has_char(shape.unicode_at(0)), "%s can be drawn" % shape)


func test_a_mouse_click_leaves_the_splash() -> void:
	var game: Node = await _make_game()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = get_viewport().get_visible_rect().get_center()
	click.global_position = click.position
	click.pressed = true
	game.main_menu.show_preparing(0.5, false)
	get_viewport().push_input(click, true)
	assert_true(game.main_menu.is_splash_active(), "Not while preparing")
	game.main_menu.show_preparing(1.0, false)
	get_viewport().push_input(click, true)
	assert_false(game.main_menu.is_splash_active())


func test_splash_waits_for_the_graphics_to_be_prepared() -> void:
	var game: Node = await _make_game()
	var menu: KnightLoreMainMenu = game.main_menu
	menu.show_preparing(0.5, true)
	game._gamepad._input(_button(JOY_BUTTON_A))
	assert_true(menu.is_splash_active(), "Buttons are ignored while preparing")
	assert_string_contains(menu._press_key_label.text, "50%")
	menu.show_preparing(1.0, true)
	assert_eq(menu._press_key_label.text, KnightLoreMainMenu.PRESS_KEY_TEXT)
	game._gamepad._input(_button(JOY_BUTTON_A))
	assert_false(menu.is_splash_active())


func test_controller_shortcuts_during_play() -> void:
	var game: Node = await _make_game()
	var pad: KlGamepadDirector = game._gamepad
	game.main_menu.visible = false
	game._execute_start_game({})
	await wait_process_frames(2)
	assert_null(pad._active_menu())
	pad._input(_button(JOY_BUTTON_START))
	assert_true(game.pause_menu.visible)
	pad._input(_button(JOY_BUTTON_START))
	assert_false(game.pause_menu.visible)
	assert_false(get_tree().paused)
	pad._input(_button(JOY_BUTTON_BACK))
	assert_true(game._map_dialog.visible)
	var before: int = game._map_dialog._selected_room_id
	pad._input(_button(JOY_BUTTON_DPAD_LEFT))
	pad._input(_button(JOY_BUTTON_DPAD_UP))
	assert_ne(game._map_dialog._selected_room_id, before, "D-pad moves around the map")
	pad._input(_button(JOY_BUTTON_A))
	assert_true(game._hint_dialog.visible, "A shows the hint for the selected room")
	pad._input(_button(JOY_BUTTON_B))
	assert_false(game._hint_dialog.visible)
	pad._input(_button(JOY_BUTTON_B))
	assert_false(game._map_dialog.visible)
	assert_false(get_tree().paused)
	assert_string_contains(game.hud._control_label.text, "Pause")
	assert_false(game.hud._control_label.text.contains("[Tab]"), "Prompts show controller buttons")
	pad._on_joy_connection_changed(0, false)
	assert_true(game.pause_menu.visible, "Losing the controller pauses the game")
	assert_string_contains(game.hud._control_label.text, "[Tab]")

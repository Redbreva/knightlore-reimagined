extends GutTest
## Keyboard shortcuts while the game is paused, sent as real key presses.

var _game: Node


func before_each() -> void:
	_game = (load("res://game/knight_lore_game.tscn") as PackedScene).instantiate()
	add_child_autofree(_game)
	await wait_process_frames(2)
	_game.main_menu.visible = false
	_game._execute_start_game({})
	await wait_process_frames(2)


func after_each() -> void:
	get_tree().paused = false


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = pressed
		get_viewport().push_input(ev)
		await get_tree().process_frame


func test_p_and_escape_open_and_close_the_pause_menu() -> void:
	for key: Key in [KEY_P, KEY_ESCAPE]:
		await _press(key)
		assert_true(_game.pause_menu.visible, "%s pauses" % OS.get_keycode_string(key))
		assert_true(get_tree().paused)
		await _press(key)
		assert_false(_game.pause_menu.visible, "%s resumes" % OS.get_keycode_string(key))
		assert_false(get_tree().paused)


func test_escape_closes_only_the_window_on_top() -> void:
	await _press(KEY_P)
	_game._on_open_settings()
	await _press(KEY_ESCAPE)
	assert_false(_game._settings_dialog.visible)
	assert_true(_game.pause_menu.visible, "Settings closes first")
	_game._on_open_save_dialog()
	await _press(KEY_P)
	assert_false(_game._save_load_dialog.visible)
	assert_true(_game.pause_menu.visible, "Save Game closes first")
	assert_true(get_tree().paused)
	await _press(KEY_ESCAPE)
	assert_false(get_tree().paused)


func test_the_other_keys_shown_on_the_pause_menu_work() -> void:
	await _press(KEY_P)
	var rotational: bool = _game._use_rotational
	await _press(KEY_TAB)
	assert_ne(_game._use_rotational, rotational, "Tab changes the controls")
	var muted: bool = _game.audio_manager.muted
	await _press(KEY_N)
	assert_ne(_game.audio_manager.muted, muted, "N switches the sound")
	await _press(KEY_N)
	assert_true(_game.pause_menu.visible)
	await _press(KEY_M)
	assert_true(_game._map_dialog.visible, "M opens the map")
	await _press(KEY_P)
	assert_false(_game._map_dialog.visible)
	assert_false(get_tree().paused, "Closing the map goes back to the game")
	await _press(KEY_P)
	await _press(KEY_H)
	assert_true(_game._hint_dialog.visible, "H opens the hint")
	await _press(KEY_ESCAPE)
	assert_false(get_tree().paused)
	await _press(KEY_P)
	await _press(KEY_R)
	assert_false(_game.pause_menu.visible, "R restarts")
	assert_false(get_tree().paused)

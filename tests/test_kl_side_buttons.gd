extends GutTest
## The optional icon columns either side of the room.

var _game: Node
var _saved_settings: String = ""


func before_each() -> void:
	_saved_settings = FileAccess.get_file_as_string("user://settings.json") if FileAccess.file_exists("user://settings.json") else ""
	_game = (load("res://game/knight_lore_game.tscn") as PackedScene).instantiate()
	add_child_autofree(_game)
	await wait_process_frames(2)
	_game.main_menu.visible = false
	_game._execute_start_game({})
	_game._current_settings["side_buttons"] = true
	await wait_process_frames(2)


func after_each() -> void:
	get_tree().paused = false
	if _saved_settings.is_empty():
		DirAccess.remove_absolute("user://settings.json")
	else:
		FileAccess.open("user://settings.json", FileAccess.WRITE).store_string(_saved_settings)


func _click(action: StringName) -> void:
	_game._side_buttons.get_button(action).pressed.emit()
	await wait_physics_frames(3)


func test_buttons_are_off_until_switched_on_in_settings() -> void:
	assert_false(_game._settings_dialog.get_settings()["side_buttons"])
	_game._apply_settings({"side_buttons": false})
	assert_false(_game._side_buttons.visible)
	_game._on_open_settings()
	_game._settings_dialog._on_side_buttons_toggled()
	assert_true(_game._side_buttons.visible, "Shown at once")
	assert_false(_game.hud._top_right_panel.visible)


func test_map_hint_and_pause_open() -> void:
	await _click(&"map")
	assert_true(_game._map_dialog.visible)
	_game._map_dialog.close()
	await _click(&"hint")
	assert_true(_game._hint_dialog.visible)
	_game._hint_dialog.close()
	await _click(&"pause")
	assert_true(_game.pause_menu.visible)


func test_save_and_settings_pause_the_game_and_resume_it_when_closed() -> void:
	for pair: Array in [[&"save", _game._save_load_dialog], [&"settings", _game._settings_dialog]]:
		await _click(pair[0])
		assert_true(pair[1].visible, "%s opens" % pair[0])
		assert_true(get_tree().paused)
		pair[1].close()
		assert_false(get_tree().paused, "%s resumes play" % pair[0])


func test_camera_movement_and_sound_switch() -> void:
	var before: Array = [_game._camera_mode, _game._use_rotational, _game.audio_manager.muted]
	for action: StringName in [&"camera", &"movement", &"sound"]:
		await _click(action)
	assert_ne(_game._camera_mode, before[0])
	assert_ne(_game._use_rotational, before[1])
	assert_ne(_game.audio_manager.muted, before[2])
	await _click(&"sound")


func test_pick_up_drop_uses_the_same_rules_as_the_key() -> void:
	await wait_physics_frames(20)
	_game.session.inventory.assign([-1, 3, -1])
	await _click(&"pick_up_drop")
	assert_eq(Array(_game.session.inventory), [-1, -1, 3], "An empty drop slot moves the charms along")


func test_quit_needs_a_second_click_and_stops_the_game_behind_the_title() -> void:
	await _click(&"quit")
	assert_false(_game.main_menu.visible, "One click only asks")
	await _click(&"quit")
	assert_true(_game.main_menu.visible)
	assert_false(_game._side_buttons.visible)
	var clock: float = _game.session.half_day_progress
	await wait_physics_frames(20)
	assert_eq(_game.session.half_day_progress, clock, "The day does not go on behind the title")


func test_buttons_never_take_the_keyboard_focus() -> void:
	for action: StringName in _game._side_buttons._buttons:
		assert_eq(_game._side_buttons.get_button(action).focus_mode, Control.FOCUS_NONE)

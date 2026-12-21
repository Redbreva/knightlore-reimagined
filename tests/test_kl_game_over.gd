extends GutTest
## Running out of lives, and going back to a saved game afterwards.

const SAVE_DIR := "user://test_saves"

var _game: Node
var _slot: String = SAVE_DIR + "/slot_1.json"


func before_each() -> void:
	DirAccess.remove_absolute(_slot)
	_game = (load("res://game/knight_lore_game.tscn") as PackedScene).instantiate()
	add_child_autofree(_game)
	await wait_process_frames(2)
	_game._save_load_dialog.save_dir = SAVE_DIR
	_game.main_menu.visible = false
	_game._execute_start_game({})
	_game._apply_settings({"lives_mode": "normal", "side_buttons": false})
	await wait_process_frames(2)


func after_each() -> void:
	get_tree().paused = false
	DirAccess.remove_absolute(_slot)


func _lose_all_lives() -> int:
	var deaths: int = 0
	while not _game.session.game_over and deaths < 20:
		_game._finish_player_death()
		deaths += 1
	return deaths


func _save_with_three_charms() -> void:
	_game.session.charms_collected = 3
	_game.session.lives = 4
	_game.save_game_to_slot(1, _slot)


func _press(key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	_game._unhandled_input(ev)


func test_play_goes_on_at_no_lives_and_ends_on_the_next_death() -> void:
	assert_eq(_game.session.lives, 5)
	assert_eq(_lose_all_lives(), 6)
	assert_true(_game.hud._end_overlay.visible)


func test_without_a_save_nothing_is_offered_to_load() -> void:
	_lose_all_lives()
	assert_false(_game.hud._end_load_btn.visible)
	_press(KEY_L)
	assert_false(_game._save_load_dialog.visible)


func test_a_saved_game_can_be_loaded_from_the_game_over_screen() -> void:
	_save_with_three_charms()
	_lose_all_lives()
	assert_eq(_game.score_sequencer.get_current_cue(), "game_over")
	assert_true(_game.hud._end_load_btn.visible)
	_game.hud._end_load_btn.pressed.emit()
	assert_true(_game._save_load_dialog.visible)
	assert_true(get_tree().paused)
	_game._save_load_dialog._on_slot_pressed(1)
	assert_false(_game.hud._end_overlay.visible, "The Game Over box goes")
	assert_false(get_tree().paused)
	assert_eq([_game.session.lives, _game.session.charms_collected], [4, 3])
	assert_false(_game.session.game_over)
	assert_string_starts_with(_game.score_sequencer.get_current_cue(), "gameplay", "Music")


func test_cancelling_the_load_returns_to_game_over() -> void:
	_save_with_three_charms()
	_lose_all_lives()
	_press(KEY_L)
	assert_true(_game._save_load_dialog.visible)
	_game._save_load_dialog.close()
	assert_true(_game.hud._end_overlay.visible)
	assert_true(_game.session.game_over)


func test_controller_opens_the_load_window_at_game_over() -> void:
	_save_with_three_charms()
	_lose_all_lives()
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_Y
	ev.pressed = true
	_game._gamepad._input(ev)
	assert_true(_game._save_load_dialog.visible)
	assert_string_contains(_game.hud._end_load_btn.text, KlGamepad.button_name(JOY_BUTTON_Y))


func test_load_key_does_nothing_during_play() -> void:
	_save_with_three_charms()
	_press(KEY_L)
	assert_false(_game._save_load_dialog.visible)


func test_a_finished_game_cannot_be_saved() -> void:
	_lose_all_lives()
	_game._toggle_pause()
	assert_true(_game.pause_menu._save_btn.disabled)
	_game._on_open_save_dialog()
	assert_false(_game._save_load_dialog.visible)
	_game._toggle_pause()
	_game._start_session()
	_game._toggle_pause()
	assert_false(_game.pause_menu._save_btn.disabled)


func test_menu_music_stops_when_a_game_is_loaded_from_the_title() -> void:
	_save_with_three_charms()
	_game._on_return_to_main_menu()
	assert_eq(_game.score_sequencer.get_current_cue(), "menu")
	_game._on_load_game_selected(1, _slot)
	assert_string_starts_with(_game.score_sequencer.get_current_cue(), "gameplay", "Music")


func test_more_lives_work_at_once_and_loading_brings_back_the_saved_ones() -> void:
	_save_with_three_charms()
	_game._apply_settings({"lives_mode": "infinite", "side_buttons": true})
	_game._finish_player_death()
	assert_eq(_game.session.lives, KnightLoreSession.INFINITE_LIVES)
	_game.load_game_from_slot(1, _slot)
	assert_eq(_game.session.lives, 4)
	assert_eq(_game._current_settings["lives_mode"], "normal")
	assert_true(_game._current_settings["side_buttons"], "Not part of the saved game")

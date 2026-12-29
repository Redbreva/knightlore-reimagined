class_name KlControlsDialog
extends CanvasLayer
## Lists every control on one screen, opened from the pause menu: the keyboard, and the buttons
## as they are named on the connected controller.

signal closed()

const GOLD := Color(1.0, 0.88, 0.35)
const CREAM := Color(0.95, 0.88, 0.72)
const IN_PAUSE_MENU := "Pause menu"

var _grid: GridContainer
var _close_btn: Button


func _init() -> void:
	name = "KlControlsDialog"
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build_ui()


func open(show_controller: bool) -> void:
	refresh(show_controller)
	visible = true


func close() -> void:
	visible = false
	closed.emit()


## Fills in the list. The controller column is left out when there is no controller.
func refresh(show_controller: bool) -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_grid.columns = 3 if show_controller else 2
	var pad_name: String = "PlayStation" if KlGamepad.uses_playstation_names() else "Controller"
	_add_row(["", "Keyboard", pad_name], GOLD)
	for row: Array in _get_rows():
		_add_row(row, CREAM)


## Each row is an action, its key and its controller button.
func _get_rows() -> Array:
	var shoulders: String = "L1, R1, L2 or R2" if KlGamepad.uses_playstation_names() else "LB, RB, LT or RT"
	return [
		["Move", "Arrow keys or W A S D", "Left stick or D-pad"],
		["Jump", "Space", KlGamepad.button_name(JOY_BUTTON_A)],
		["Pick up / drop", "E or Enter", KlGamepad.button_name(JOY_BUTTON_X)],
		["Pull a block (hold, and walk away)", "Shift", shoulders],
		["Room hint", "H", KlGamepad.button_name(JOY_BUTTON_Y)],
		["Castle map", "M", KlGamepad.button_name(JOY_BUTTON_BACK)],
		["Pause", "Esc or P", KlGamepad.button_name(JOY_BUTTON_START)],
		["Select in menus", "Mouse", KlGamepad.button_name(JOY_BUTTON_A)],
		["Go back in menus", "Esc", KlGamepad.button_name(JOY_BUTTON_B)],
		["Movement style", "Tab", IN_PAUSE_MENU],
		["Camera angle", "F1", IN_PAUSE_MENU],
		["Sound on / off", "N", IN_PAUSE_MENU],
		["Restart at once", "R", IN_PAUSE_MENU],
		["Play again after Game Over", "Enter or R", KlGamepad.button_name(JOY_BUTTON_A)],
		["Load a game after Game Over", "L", KlGamepad.button_name(JOY_BUTTON_Y)],
	]


func _add_row(cells: Array, color: Color) -> void:
	for column: int in _grid.columns:
		var label := Label.new()
		label.text = str(cells[column])
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", color if column > 0 else GOLD)
		_grid.add_child(label)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.name = "ControlsBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.03, 0.06, 0.70)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.name = "ControlsCenter"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.name = "ControlsPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.12, 0.97)
	style.border_color = Color(0.92, 0.78, 0.35, 0.90)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 20
	style.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "CONTROLS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", GOLD)
	vbox.add_child(title)
	vbox.add_child(HSeparator.new())

	_grid = GridContainer.new()
	_grid.name = "ControlsGrid"
	_grid.add_theme_constant_override("h_separation", 40)
	_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_grid)
	vbox.add_child(HSeparator.new())

	_close_btn = Button.new()
	_close_btn.text = "Back"
	_close_btn.custom_minimum_size = Vector2(200, 36)
	_close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_btn.pressed.connect(close)
	vbox.add_child(_close_btn)


## Holds back the other shortcuts while the list is up, so that trying a key does not set it off
## in the pause menu behind.
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey) or (event as InputEventKey).meta_pressed:
		return
	get_viewport().set_input_as_handled()
	if event.is_pressed() and not event.is_echo():
		if (event as InputEventKey).keycode in [KEY_ESCAPE, KEY_P, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			close()

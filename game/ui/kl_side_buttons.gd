class_name KlSideButtons
extends CanvasLayer
## Optional columns of icon buttons either side of the room, so the map, hints, saving and so on
## are one click away without opening a menu or remembering a key. Switched on in Settings.

signal action_pressed(action: StringName)

const ICON_DIR := "res://assets/ui/icons/"
const COLUMN_WIDTH: float = 112.0
const BUTTON_HEIGHT: float = 88.0
const GAP: float = 8.0
## Half the width of the widest room and its scrolls, as a share of the screen height.
const ROOM_HALF_WIDTH_RATIO: float = 0.53
const CONFIRM_SECONDS: float = 4.0

const GOLD := Color(0.95, 0.80, 0.42)
const WARNING := Color(1.0, 0.50, 0.38)

## Action, icon, caption, key, and controller button (-1 for none).
const LEFT: Array = [
	[&"map", "map", "Map", "M", JOY_BUTTON_BACK],
	[&"hint", "hint", "Hint", "H", JOY_BUTTON_Y],
	[&"pick_up_drop", "pick_up_drop", "Pick up / Drop", "E", JOY_BUTTON_X],
	[&"camera", "camera", "Camera", "F1", -1],
	[&"movement", "move", "Movement", "Tab", -1],
]
const RIGHT: Array = [
	[&"pause", "pause", "Pause", "P", JOY_BUTTON_START],
	[&"save", "save", "Save Game", "", -1],
	[&"sound", "sound_on", "Sound", "N", -1],
	[&"settings", "settings", "Settings", "", -1],
	[&"quit", "quit", "Quit to Title", "", -1],
]

var _columns: Array[VBoxContainer] = []
var _buttons: Dictionary = {}
var _specs: Dictionary = {}
var _shapes: Dictionary = {}
var _shown_icons: Dictionary = {}
var _gamepad_prompts: bool = false
var _quit_confirm_left: float = 0.0


func _init() -> void:
	name = "KlSideButtons"
	layer = 19
	visible = false
	for specs: Array in [LEFT, RIGHT]:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", int(GAP))
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for spec: Array in specs:
			column.add_child(_make_button(spec))
		add_child(column)
		_columns.append(column)
	_refresh_captions()


func _ready() -> void:
	get_viewport().size_changed.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if _quit_confirm_left > 0.0:
		_quit_confirm_left -= delta
		if _quit_confirm_left <= 0.0:
			_refresh_captions()


func set_gamepad_prompts(enabled: bool) -> void:
	_gamepad_prompts = enabled
	_refresh_captions()


## Matches the icons to the current movement style and sound.
func set_state(rotational: bool, muted: bool) -> void:
	_set_icon(&"movement", "turn" if rotational else "move")
	_set_icon(&"sound", "sound_off" if muted else "sound_on")


func get_button(action: StringName) -> Button:
	return _buttons.get(action) as Button


func _make_button(spec: Array) -> Button:
	var button := Button.new()
	button.name = String(spec[0]).to_pascal_case()
	button.custom_minimum_size = Vector2(COLUMN_WIDTH, BUTTON_HEIGHT)
	# Never take the focus, or Space and Enter would press the button instead of playing.
	button.focus_mode = Control.FOCUS_NONE
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 32)
	button.add_theme_constant_override("h_separation", 2)
	button.add_theme_constant_override("line_spacing", -2)
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.6))
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, _make_style(state))
	button.pressed.connect(_on_pressed.bind(spec[0]))
	var shape := Label.new()
	shape.add_theme_font_size_override("font_size", 19)
	shape.add_theme_color_override("font_color", GOLD)
	shape.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shape.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shape.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shape.offset_top = -29.0
	shape.offset_bottom = -3.0
	button.add_child(shape)
	_shapes[spec[0]] = shape
	_buttons[spec[0]] = button
	_specs[spec[0]] = spec
	_set_icon(spec[0], spec[1])
	_set_colour(button, GOLD)
	return button


func _make_style(state: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = {
		"normal": Color(0.08, 0.07, 0.06, 0.84),
		"hover": Color(0.24, 0.17, 0.09, 0.95),
		"pressed": Color(0.42, 0.28, 0.11, 0.98),
	}[state]
	style.border_color = Color(0.72, 0.56, 0.26, 0.85) if state == "normal" else Color(0.98, 0.82, 0.42)
	style.set_border_width_all(1 if state == "normal" else 2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6.0)
	return style


func _set_colour(button: Button, colour: Color) -> void:
	for state: String in ["", "_hover", "_pressed"]:
		var shown: Color = colour if state.is_empty() else colour.lightened(0.35)
		button.add_theme_color_override("font%s_color" % state, shown)
		button.add_theme_color_override("icon%s_color" % ("_normal" if state.is_empty() else state), shown)


func _set_icon(action: StringName, icon: String) -> void:
	if _shown_icons.get(action, "") == icon:
		return
	_shown_icons[action] = icon
	get_button(action).icon = load(ICON_DIR + icon + ".svg") as Texture2D


func _refresh_captions() -> void:
	for action: StringName in _buttons:
		var spec: Array = _specs[action]
		var key: String = "[%s]" % spec[3] if not str(spec[3]).is_empty() else ""
		if _gamepad_prompts:
			key = KlGamepad.button_prompt(spec[4]) if int(spec[4]) >= 0 else ""
		# A shape is too small to read at the caption's size, so it gets a larger label of its own.
		var shape: bool = KlGamepad.is_shape(key)
		(_shapes[action] as Label).text = key if shape else ""
		get_button(action).text = str(spec[2]) + ("\n" + (" " if shape else key) if not key.is_empty() else "")
	_quit_confirm_left = 0.0
	_set_colour(get_button(&"quit"), GOLD)


func _on_pressed(action: StringName) -> void:
	# Quitting loses unsaved progress, so it takes a second click.
	if action == &"quit" and _quit_confirm_left <= 0.0:
		_quit_confirm_left = CONFIRM_SECONDS
		get_button(&"quit").text = "Not saved?\nClick again"
		_set_colour(get_button(&"quit"), WARNING)
		return
	_refresh_captions()
	action_pressed.emit(action)


## Puts each column just outside the widest room, shrinking if the window is narrow.
func _layout() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var room_edge: float = view.x * 0.5 - view.y * ROOM_HALF_WIDTH_RATIO
	var column_height: float = BUTTON_HEIGHT * LEFT.size() + GAP * (LEFT.size() - 1)
	var fit: float = clampf(minf((room_edge - 16.0) / COLUMN_WIDTH, (view.y - 110.0) / column_height), 0.5, 1.15)
	for i: int in range(_columns.size()):
		var column: VBoxContainer = _columns[i]
		column.scale = Vector2.ONE * fit
		column.size = Vector2(COLUMN_WIDTH, column_height)
		var x: float = maxf(room_edge - 14.0 - COLUMN_WIDTH * fit, 4.0)
		if i == 1:
			x = view.x - x - COLUMN_WIDTH * fit
		column.position = Vector2(x, (view.y - column_height * fit) * 0.5 + 8.0)

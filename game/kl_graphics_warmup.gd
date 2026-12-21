class_name KlGraphicsWarmup
extends Node
## Draws a few representative rooms out of sight behind the title screen, so the graphics driver
## compiles everything it needs there. Otherwise each new effect freezes the game the first time
## it appears: about 30 seconds on entering the castle, then about 4 for each new style of room.
## The driver remembers the results, so later launches only take a moment.

signal progress_changed(fraction: float, first_time: bool)
signal finished()

const READY_PATH := "user://graphics_ready.cfg"
const FRAMES_PER_STEP: int = 3

## Between them these rooms use every wall, floor, hazard and prop style.
const ROOMS: Array[int] = [68, 116, 8, 109, 84, 33, 132, 136]

const NIGHT_ROOM: int = 136

var first_time: bool = false

var _room_builder: RoomBuilder
var _kl_data: KnightLoreData
var _viewport: SubViewport


func _init(room_builder: RoomBuilder = null, kl_data: KnightLoreData = null, viewport: SubViewport = null) -> void:
	name = "KlGraphicsWarmup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_room_builder = room_builder
	_kl_data = kl_data
	_viewport = viewport


static func is_supported() -> bool:
	return DisplayServer.get_name() != "headless" and not OS.has_feature("web")


func run(high_quality: bool) -> void:
	var signature: String = _get_signature(high_quality)
	first_time = not _is_ready_for(signature)
	var steps: Array[Callable] = []
	# The first room is lit one effect at a time, to keep the progress display moving.
	for stage: int in range(4):
		steps.append(_build_room.bind(ROOMS[0], stage))
	for i: int in range(1, ROOMS.size()):
		steps.append(_build_room.bind(ROOMS[i], 4))

	for i: int in range(steps.size()):
		progress_changed.emit(float(i) / steps.size(), first_time)
		# Let the progress display reach the screen before the next step holds everything up.
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var room: Node3D = steps[i].call()
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for _frame: int in range(FRAMES_PER_STEP):
			await RenderingServer.frame_post_draw
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		await get_tree().process_frame
		room.free()

	_mark_ready_for(signature)
	progress_changed.emit(1.0, first_time)
	finished.emit()


func _build_room(room_id: int, stage: int) -> Node3D:
	var room := Node3D.new()
	room.name = "WarmupRoom_%03d_%d" % [room_id, stage]
	room.process_mode = Node.PROCESS_MODE_DISABLED
	_viewport.add_child(room)
	var preset: String = "castle_moonlight_night" if room_id == NIGHT_ROOM else "castle_stone_skylight"
	var build: Dictionary = _room_builder.build_knight_lore_room(room, room_id, _kl_data, preset, "true_isometric", true)
	var lighting: DioramaLighting = build.get("lighting") as DioramaLighting
	if lighting != null and stage < 3:
		_limit_effects(lighting, stage)
	# Once by day and once by night covers the characters, charms and sparkles.
	if stage == 3 or room_id == NIGHT_ROOM:
		_add_characters_and_items(room, build.get("room_dims", Vector3(8.0, 6.0, 8.0)))
	return room


## Stage 0 is plain sunlight, 1 adds the area lights and 2 the bounced light. Stage 3 is everything.
func _limit_effects(lighting: DioramaLighting, stage: int) -> void:
	var env: Environment = lighting.world_environment.environment
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.volumetric_fog_enabled = false
	env.glow_enabled = false
	if stage < 2:
		lighting.voxel_gi.data = null
	if stage < 1:
		for light: AreaLight3D in lighting.area_lights:
			light.visible = false


func _add_characters_and_items(room: Node3D, dims: Vector3) -> void:
	var centre := Vector3(dims.x * 0.5, 1.0, dims.z * 0.5)
	for type_id: int in range(KnightLoreSession.ITEM_GLBS.size()):
		var item := KlSpecialItem.new()
		room.add_child(item)
		item.configure(-1, type_id, centre + Vector3(type_id * 0.5 - 2.0, 0.0, 1.0))
	for is_wulf: bool in [false, true]:
		var figure := PlayerController.new()
		figure.input_locked = true
		figure.position = centre + Vector3(1.0 if is_wulf else -1.0, 0.0, 0.0)
		room.add_child(figure)
		figure.set_night_form(is_wulf)
	for effect: StringName in KlSparkleVfx.PRESETS:
		KlSparkleVfx.spawn_burst(room, centre, effect)


func _get_signature(high_quality: bool) -> String:
	return "%s|%s|%s" % [Engine.get_version_info().get("string", ""), RenderingServer.get_video_adapter_name(), "high" if high_quality else "fast"]


func _is_ready_for(signature: String) -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(READY_PATH) == OK and bool(cfg.get_value("ready", signature.md5_text(), false))


func _mark_ready_for(signature: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(READY_PATH)
	cfg.set_value("ready", signature.md5_text(), true)
	cfg.save(READY_PATH)

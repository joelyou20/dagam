extends Node
signal changed(key: String, value: bool)
signal restored
var _values: Dictionary = {}

func _ready() -> void:
	_values = starting_flags()

func starting_flags() -> Dictionary:
	var defaults = load("res://Resources/flags.tres")
	var flags := {}

	for flag in defaults.flags:
		flags[str(flag.key)] = flag.value

	return flags

func set_flag(key: Variant, value := true) -> void:
	var id := str(key)

	if _values.get(id, false) == value:
		return

	_values[id] = value
	changed.emit(id, value)

func is_flag_set(key: Variant) -> bool:
	return _values.get(str(key), false)

func arm_zone_flag(flag: ZoneFlag) -> void:
	var id := flag.saved_key()

	if not flag.key.is_empty() and not flag.zone_scene.is_empty() and not _values.has(id):
		_values[id] = false

func activate_zone_flags(scene_path: String) -> void:
	var prefix := ZoneFlag.prefix_for_zone(scene_path)

	for id: String in _values.keys():
		if id.begins_with(prefix) and not _values.get(id, true):
			set_flag(id)

func clear_zone_flag(flag: ZoneFlag) -> void:
	var id := flag.saved_key()
	var was_active := is_flag_set(id)

	if _values.erase(id) and was_active:
		changed.emit(id, false)

func toggle_flag(key: Variant) -> void:
	set_flag(key, not is_flag_set(key))

func save_flags() -> Dictionary:
	return _values.duplicate()

func load_flags(data: Dictionary) -> void:
	_values = data.duplicate()
	restored.emit()

func valid_flags(data: Variant) -> bool:
	return (
		data is Dictionary
		and data.keys().all(
			func(key): return key is String and not key.is_empty() and data[key] is bool
		)
	)

func apply_visibility(
	target: CanvasItem,
	key: String,
	visible_when_set: bool,
	collision_shape: CollisionShape2D = null
) -> void:
	var visible := is_flag_set(key) == visible_when_set

	target.visible = visible

	if collision_shape != null:
		collision_shape.set_deferred("disabled", not visible)

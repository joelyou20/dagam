extends Node
signal changed(key: String, value: bool)
signal restored
var _values: Dictionary = {}

func _ready() -> void:
	var defaults = load("res://Resources/flags.tres")

	for flag in defaults.flags:
		_values[str(flag.key)] = flag.value

func set_flag(key: Variant, value := true) -> void:
	var id := str(key)

	if _values.get(id, false) == value:
		return

	_values[id] = value
	changed.emit(id, value)

func is_flag_set(key: Variant) -> bool:
	return _values.get(str(key), false)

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

class_name FlagTask
extends Task
@export var flag: FlagData
@export var flag_key := ""
var is_flag_set: Callable

func validate_task() -> bool:
	var read_flag := is_flag_set if is_flag_set.is_valid() else FlagManager.is_flag_set

	if flag != null:
		return read_flag.call(flag.key) == flag.value

	return not flag_key.is_empty() and read_flag.call(flag_key)

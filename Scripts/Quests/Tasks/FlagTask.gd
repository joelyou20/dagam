class_name FlagTask
extends Task
@export var flag: FlagData
var is_flag_set: Callable

func validate_task() -> bool:
	var read_flag := is_flag_set if is_flag_set.is_valid() else FlagManager.is_flag_set

	return flag != null and read_flag.call(flag.key) == flag.value

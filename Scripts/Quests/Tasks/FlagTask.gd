class_name FlagTask
extends Task
@export var flag: FlagData
var flag_manager: Node

func validate_task() -> bool:
	return (
		flag != null
		and (
			(flag_manager if flag_manager != null else FlagManager).is_flag_set(flag.key)
			== flag.value
		)
	)

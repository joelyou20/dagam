class_name QuestRequirement
extends Resource

@export var flags: Array[FlagData.FlagName]
@export var tasks: Array[Task]

var is_flag_set: Callable

func validate_requirements():
	var requirements_met: bool = true

	for flag in flags:
		var read_flag := is_flag_set if is_flag_set.is_valid() else FlagManager.is_flag_set

		if not read_flag.call(flag):
			requirements_met = false

	for task in tasks:
		if !task.validate_task():
			requirements_met = false

	return requirements_met

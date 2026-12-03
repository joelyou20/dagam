class_name QuestRequirement
extends Resource

@export var flags: Array[FlagData.FlagName]
@export var tasks: Array[Task]

var flag_manager: Node

func validate_requirements():
	var requirements_met: bool = true

	for flag in flags:
		if !(flag_manager if flag_manager != null else FlagManager).is_flag_set(flag):
			requirements_met = false

	for task in tasks:
		if !task.validate_task():
			requirements_met = false

	return requirements_met

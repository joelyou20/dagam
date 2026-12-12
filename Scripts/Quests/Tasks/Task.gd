class_name Task
extends Resource
@export var id := ""
@export var description := ""

func validate_task() -> bool:
	return true

func display_description() -> String:
	return description

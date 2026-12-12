class_name OnSourceActionTrigger
extends SpawnCondition

@export var action: StringName = &"pickup"

func matches(event: StringName, _source_position: Vector2, _observer_position: Vector2) -> bool:
	return event == action

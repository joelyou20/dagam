class_name OnInteractTrigger
extends SpawnCondition

func matches(event: StringName, _source_position: Vector2, _observer_position: Vector2) -> bool:
	return event == &"interact"

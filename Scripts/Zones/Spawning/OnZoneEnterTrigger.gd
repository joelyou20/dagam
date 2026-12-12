class_name OnZoneEnterTrigger
extends SpawnCondition
## The spawner remembers the result for each source for the current day.

func matches(event: StringName, _source_position: Vector2, _observer_position: Vector2) -> bool:
	return event == &"zone_visit"

class_name OnPlayerApproachTrigger
extends SpawnCondition

@export_range(1.0, 512.0) var radius_pixels := 96.0

func matches(event: StringName, source_position: Vector2, observer_position: Vector2) -> bool:
	return (
		event == &"player_approach"
		and source_position.distance_to(observer_position) <= radius_pixels
	)

class_name WildlifeMovement
extends Resource
@export_range(0.0, 10.0) var pause_seconds := 0.8
@export_range(0.1, 200.0) var walk_speed := 15.0

func choose_destination(_context: WildlifeMovementContext) -> Vector2:
	return Vector2.INF

func speed(_context: WildlifeMovementContext) -> float:
	return walk_speed

func validation_errors() -> Array[String]:
	var errors: Array[String] = []

	if (
		not is_finite(walk_speed)
		or walk_speed <= 0
		or not is_finite(pause_seconds)
		or pause_seconds < 0
	):
		errors.append("Invalid wildlife movement speed or pause")

	return errors

extends WildlifeWanderMovement
@export_range(0.0, 1000.0) var alert_distance := 115.0
@export_range(0.1, 200.0) var escape_speed := 26.0

func is_threatened(context: WildlifeMovementContext) -> bool:
	return (
		context.threat.is_finite() and context.position.distance_to(context.threat) < alert_distance
	)

func choose_destination(context: WildlifeMovementContext) -> Vector2:
	if not is_threatened(context):
		return super.choose_destination(context)

	var points := candidates(context, true)

	points.sort_custom(
		func(a, b):
			return a.distance_squared_to(context.threat) > b.distance_squared_to(context.threat)
	)

	return points[0] if not points.is_empty() else Vector2.INF

func speed(context: WildlifeMovementContext) -> float:
	return escape_speed if is_threatened(context) else walk_speed

func validation_errors() -> Array[String]:
	var errors := super.validation_errors()

	if (
		not is_finite(alert_distance)
		or alert_distance < 0
		or not is_finite(escape_speed)
		or escape_speed <= 0
	):
		errors.append("Invalid wildlife avoidance settings")

	return errors

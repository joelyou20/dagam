extends RandomPatrolAI
@export_range(0.0, 1000.0) var alert_distance := 115.0
@export_range(0.1, 200.0) var escape_speed := 26.0

@export var require_vision_cone := false
@export_range(1.0, 360.0) var vision_angle_degrees := 120.0

func is_threatened(context: SpriteMovementContext) -> bool:
	if not context.threat.is_finite():
		return false

	var toward_threat := context.threat - context.position

	if toward_threat.length() >= alert_distance:
		return false

	if not require_vision_cone or toward_threat.is_zero_approx():
		return true

	var minimum_dot := cos(deg_to_rad(vision_angle_degrees * 0.5))

	return context.facing.dot(toward_threat.normalized()) >= minimum_dot

func choose_destination(context: SpriteMovementContext) -> Vector2:
	if not is_threatened(context):
		return super.choose_destination(context)

	var points := candidates(context, true)

	points.sort_custom(
		func(a, b):
			return a.distance_squared_to(context.threat) > b.distance_squared_to(context.threat)
	)

	return points[0] if not points.is_empty() else Vector2.INF

func speed(context: SpriteMovementContext) -> float:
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

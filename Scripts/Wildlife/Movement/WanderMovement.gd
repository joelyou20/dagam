class_name WildlifeWanderMovement
extends WildlifeMovement
@export_range(0, 20) var roam_radius := 3

func candidates(context: WildlifeMovementContext, leave_home := false) -> Array[Vector2]:
	var result: Array[Vector2] = []

	for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var point := WorldGridMath.snap(
			context.position + direction * WorldGridMath.CELL_SIZE, context.footprint
		)

		if (
			(
				leave_home
				or point.distance_to(context.anchor) <= WorldGridMath.CELL_SIZE * roam_radius
			)
			and context.can_enter.call(point)
		):
			result.append(point)

	return result

func choose_destination(context: WildlifeMovementContext) -> Vector2:
	var points := candidates(context)

	return (
		points[context.random.randi_range(0, points.size() - 1)]
		if not points.is_empty()
		else Vector2.INF
	)

func validation_errors() -> Array[String]:
	var errors := super.validation_errors()

	if roam_radius < 0 or roam_radius > 20:
		errors.append("Invalid wildlife roaming radius")

	return errors

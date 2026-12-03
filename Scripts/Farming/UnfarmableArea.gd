extends Node2D
@export var radius := Vector2(64, 48)

func contains(point: Vector2) -> bool:
	var local := to_local(point) / radius

	return local.length_squared() <= 1.0

extends Node3D
@export var radius := Vector2.ONE

func _ready() -> void:
	add_to_group("unfarmable_area")

func contains(point: Vector3) -> bool:
	var local := to_local(point)

	return Vector2(local.x / radius.x, local.z / radius.y).length_squared() <= 1.0

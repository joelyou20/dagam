extends Camera2D
## Camera limits and zoom are authored on the player scene or overridden per level.
@export_range(0, 64, 1) var look_ahead := 12.0
@export_range(0.1, 20, 0.1) var follow_speed := 5.0

func _process(delta: float) -> void:
	var direction: Vector2 = get_parent().get_node("Movement").input_direction
	var target := direction * look_ahead if not InteractionHandler.is_blocked() else Vector2.ZERO

	offset = offset.lerp(target, 1.0 - exp(-follow_speed * delta))

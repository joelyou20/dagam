@tool
extends Area2D
## A monitorable footprint, independent of whether a prop blocks movement.

func configure(size: Vector2, enabled: bool) -> void:
	var shape := RectangleShape2D.new()

	shape.size = size
	$CollisionShape2D.shape = shape
	set_deferred("monitorable", enabled)

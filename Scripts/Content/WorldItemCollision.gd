@tool
extends StaticBody2D

func configure(definition: AlchemyWorldItemDefinition, cell_size: float) -> void:
	var collider: CollisionShape2D = $CollisionShape2D
	var shape := RectangleShape2D.new()

	shape.size = definition.collision_dimensions(cell_size)
	collider.shape = shape
	collider.set_deferred("disabled", not definition.solid)

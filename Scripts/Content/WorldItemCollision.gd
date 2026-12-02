extends StaticBody3D

## Collider geometry is per-instance; definition Resources remain unchanged.

func configure(definition: AlchemyWorldItemDefinition, cell_size: float) -> void:
	var collider: CollisionShape3D = $CollisionShape3D

	collider.disabled = not definition.solid
	var shape := BoxShape3D.new()

	shape.size = definition.collision_dimensions(cell_size)
	collider.shape = shape
	collider.position.y = shape.size.y * 0.5

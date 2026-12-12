@tool
extends StaticBody2D

func configure(card_resource: CardResource, cell_size: float, solid_override := false) -> void:
	var collider: CollisionShape2D = $CollisionShape2D
	var shape := RectangleShape2D.new()

	shape.size = card_resource.collision_dimensions(cell_size)
	collider.shape = shape
	collider.set_deferred("disabled", not (card_resource.solid or solid_override))

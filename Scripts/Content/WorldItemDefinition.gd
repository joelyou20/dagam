class_name AlchemyWorldItemDefinition
extends Resource
## Placement and mutable source identity are deliberately absent from definitions.
@export var id := ""
@export var display_name := ""
@export var card_id := ""
@export var sprite_index := 0
@export var visual: ItemSpriteDefinition
@export var height := 0.2
@export var footprint := Vector2i.ONE
@export var solid := false
@export var collision_size := Vector3.ZERO
@export var ground_sprite := false
@export var interaction_priority := 3
@export var interaction_bias := 0.1
@export var properties: Dictionary = {}

func snapshot() -> Dictionary:
	var result := properties.duplicate(true)

	result.merge(
		{
			"id": id,
			"name": display_name,
			"card_id": card_id,
			"sprite": sprite_index,
			"height": height,
			"footprint": [footprint.x, footprint.y],
			"solid": solid,
			"ground_sprite": ground_sprite,
			"interaction_priority": interaction_priority,
			"interaction_bias": interaction_bias
		},
		true
	)

	if collision_size != Vector3.ZERO:
		result.collision_size = [collision_size.x, collision_size.y, collision_size.z]

	return result

func collision_dimensions(cell_size: float) -> Vector3:
	return (
		collision_size
		if collision_size != Vector3.ZERO
		else Vector3(footprint.x * cell_size * 0.8, cell_size * 0.7, footprint.y * cell_size * 0.8)
	)

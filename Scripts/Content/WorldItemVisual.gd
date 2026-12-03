@tool
extends Sprite2D
@export var item_definition: AlchemyWorldItemDefinition:
	set(value):
		item_definition = value

		if value != null and is_node_ready():
			configure(value, WorldGrid.CELL_SIZE)

func _ready() -> void:
	if item_definition != null:
		configure(item_definition, WorldGrid.CELL_SIZE)


## Scene preview and live actors use the same immutable sprite definition.

func configure(definition: AlchemyWorldItemDefinition, cell_size: float) -> float:
	var appearance := definition.visual

	texture = appearance.texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = (
		Vector2.ONE * appearance.fit(definition.height, definition.footprint.x * cell_size * 0.92)
	)
	offset = appearance.region.size * 0.5 - Vector2(appearance.used_rect.get_center())

	if not definition.ground_sprite:
		offset.y = appearance.region.size.y * 0.5 - appearance.used_rect.end.y

	return appearance.used_rect.size.y * scale.y

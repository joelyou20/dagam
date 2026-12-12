@tool
extends Sprite2D
@export var card_resource: CardResource:
	set(value):
		card_resource = value

		if value != null and is_node_ready():
			configure(value, ZoneGrid.CELL_SIZE)

func _ready() -> void:
	if card_resource != null:
		configure(card_resource, ZoneGrid.CELL_SIZE)


## Scene preview and live actors use the same sprite appearance resource.

func configure(card_resource: CardResource, cell_size: float) -> float:
	var appearance := card_resource.visual

	texture = appearance.texture()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = (
		Vector2.ONE
		* appearance.fit(card_resource.height, card_resource.size_in_cells.x * cell_size * 0.92)
	)
	offset = appearance.region.size * 0.5 - Vector2(appearance.used_rect.get_center())

	if not card_resource.ground_sprite:
		offset.y = appearance.region.size.y * 0.5 - appearance.used_rect.end.y

	return appearance.used_rect.size.y * scale.y

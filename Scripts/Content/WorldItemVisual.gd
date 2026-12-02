extends Sprite3D

## Rendering consumes authored definitions and never changes world ownership.

func configure(definition: AlchemyWorldItemDefinition, cell_size: float) -> float:
	var appearance := definition.visual

	texture = appearance.texture()
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pixel_size = minf(
		definition.height / appearance.region.size.y,
		definition.footprint.x * cell_size * 0.92 / maxi(1, appearance.used_rect.size.x)
	)
	position.y = appearance.baseline(pixel_size)

	if definition.ground_sprite:
		billboard = BaseMaterial3D.BILLBOARD_DISABLED
		rotation.x = -PI / 2
		pixel_size = (
			definition.footprint.x * cell_size * 0.92 / maxi(1, appearance.used_rect.size.x)
		)
		offset = appearance.region.size * 0.5 - Vector2(appearance.used_rect.get_center())
		position = Vector3.UP * 0.006

		return 0.02

	return appearance.used_rect.size.y * pixel_size

class_name MeadowSprite
extends RefCounted

static func add(root: Node3D, index: int, point: Vector3, height: float, width: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	var appearance: ItemSpriteDefinition = AlchemyManager.catalog.sprite_at(index)

	if appearance == null:
		push_error("Unknown decorative sprite index: " + str(index))

		return null

	sprite.texture = appearance.texture()
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = appearance.fit(height, width)
	sprite.position = point + Vector3.UP * appearance.baseline(sprite.pixel_size)
	root.add_child(sprite)

	return sprite

class_name MeadowSprite
extends RefCounted

static func add(root: Node3D, index: int, point: Vector3, height: float, width: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	var texture := AtlasTexture.new()

	texture.atlas = load("res://Assets/Sprites/MeadowPixel/forms.png")
	texture.region = Rect2((index % 4) * 64, (index / 4) * 64, 64, 64)
	var used := texture.get_image().get_used_rect()

	sprite.texture = texture
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.pixel_size = minf(height / maxi(1, used.size.y), width / maxi(1, used.size.x))
	sprite.position = point + Vector3.UP * (used.end.y - 32) * sprite.pixel_size
	root.add_child(sprite)

	return sprite

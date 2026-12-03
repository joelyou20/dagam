@tool
class_name ItemSpriteDefinition
extends Resource
## Shared appearance data. Each animated actor gets its own mutable atlas region.
@export var atlas: Texture2D
@export var region := Rect2()
@export var used_rect := Rect2i()

func texture() -> AtlasTexture:
	var result := AtlasTexture.new()

	result.atlas = atlas
	result.region = region

	return result

func copy() -> ItemSpriteDefinition:
	var result := ItemSpriteDefinition.new()

	result.atlas = atlas
	result.region = region
	result.used_rect = used_rect

	return result

func fit(height: float, width: float) -> float:
	return minf(height / maxi(1, used_rect.size.y), width / maxi(1, used_rect.size.x))

func baseline(pixel_size: float) -> float:
	return (used_rect.end.y - region.size.y * 0.5) * pixel_size

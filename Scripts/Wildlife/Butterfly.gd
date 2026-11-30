extends "res://Scripts/Wildlife/Wildlife.gd"
@export var wing_frames: Array[Vector2] = [Vector2(0, 320), Vector2(192, 320)]
@export var wing_speed := 6.0

func animate(_delta: float) -> void:
	if not wing_frames.is_empty() and visual.texture is AtlasTexture:
		visual.texture.region.position = wing_frames[int(age * wing_speed) % wing_frames.size()]

class_name WorldSpriteRegistry
extends Resource
@export var sprites: Array[WorldSpriteResource] = []

func validation_errors() -> Array[String]:
	var errors: Array[String] = []
	var ids := {}

	for sprite_resource in sprites:
		if sprite_resource == null:
			errors.append("Missing world sprite resource")
			continue

		errors.append_array(sprite_resource.validation_errors())
		var id := sprite_resource.sprite_key

		if ids.has(id):
			errors.append("Duplicate world sprite key: " + id)

		ids[id] = true

	return errors

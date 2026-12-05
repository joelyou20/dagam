extends RefCounted
const REGISTRY := "res://Resources/WorldSprites/registry.tres"
static var _registry: WorldSpriteRegistry

static func sprite_resources() -> Array[WorldSpriteResource]:
	if _registry == null:
		var candidate := load(REGISTRY) as WorldSpriteRegistry
		var errors := (
			candidate.validation_errors()
			if candidate != null
			else ["Missing world sprite registry"]
		)

		if not errors.is_empty():
			push_error("Invalid world sprite registry: " + "; ".join(errors))

			return []

		_registry = candidate

	return _registry.sprites.duplicate()

static func sprite_resource(sprite_key: String) -> WorldSpriteResource:
	for entry in sprite_resources():
		if entry.sprite_key == sprite_key:
			return entry

	return null

static func create(sprite_key: String) -> WorldSpriteController:
	var entry := sprite_resource(sprite_key)

	if entry == null:
		push_error("Unregistered world sprite: " + sprite_key)

		return null

	var actor = entry.actor_scene.instantiate()

	if not actor is WorldSpriteController:
		actor.free()
		push_error("World sprite scene must use WorldSpriteController: " + sprite_key)

		return null

	actor.sprite_resource = entry

	return actor

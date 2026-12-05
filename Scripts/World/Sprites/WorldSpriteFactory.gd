extends RefCounted
const LIBRARY := "res://Resources/WorldSprites/library.tres"
static var _library: WorldSpriteLibrary

static func sprite_resources() -> Array[WorldSpriteResource]:
	if _library == null:
		var candidate := load(LIBRARY) as WorldSpriteLibrary
		var errors := (
			candidate.validation_errors() if candidate != null else ["Missing world sprite library"]
		)

		if not errors.is_empty():
			push_error("Invalid world sprite library: " + "; ".join(errors))

			return []

		_library = candidate

	return _library.sprites.duplicate()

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

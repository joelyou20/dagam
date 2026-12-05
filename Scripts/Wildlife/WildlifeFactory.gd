extends RefCounted
const LIBRARY := "res://Resources/Wildlife/library.tres"
static var _library: WildlifeLibrary

static func definitions() -> Array[WildlifeDefinition]:
	if _library == null:
		var candidate := load(LIBRARY) as WildlifeLibrary
		var errors := (
			candidate.validation_errors() if candidate != null else ["Missing wildlife library"]
		)

		if not errors.is_empty():
			push_error("Invalid wildlife library: " + "; ".join(errors))

			return []

		_library = candidate

	return _library.species.duplicate()

static func definition(source_key: String) -> WildlifeDefinition:
	for entry in definitions():
		if entry.source_key() == source_key:
			return entry

	return null

static func create(source_key: String) -> WildlifeActor:
	var entry := definition(source_key)

	if entry == null:
		push_error("Unregistered wildlife: " + source_key)

		return null

	var actor = entry.actor_scene.instantiate()

	if not actor is WildlifeActor:
		actor.free()
		push_error("Wildlife scene must use WildlifeActor: " + source_key)

		return null

	actor.definition = entry
	actor.card_resource = entry.card

	return actor

static func create_spawner(
	level: Node2D,
	objects: Dictionary,
	cards: Dictionary,
	rolls: Dictionary,
	random: RandomNumberGenerator,
	day: int
) -> CardSourceSpawner:
	var query := LevelGridOccupancy.new(level, objects, cards)
	# Capture the query strongly; a bound RefCounted method alone does not own it.
	var can_spawn := func(point, ignore, size):
		return query.can_actor_enter_grid_cells(point, ignore, size)

	return CardSourceSpawner.new(
		definitions(), objects, rolls, random, day, level.scene_file_path, can_spawn
	)

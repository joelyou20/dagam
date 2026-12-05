class_name CardSourceSpawner
extends RefCounted
## Mutates only the supplied world records/rolls, inside the owner's transaction.
var _species: Array[WildlifeDefinition]
var _objects: Dictionary
var _spawner: Spawner
var _day: int
var _scene: String

func _init(
	species: Array[WildlifeDefinition],
	objects: Dictionary,
	rolls: Dictionary,
	random: RandomNumberGenerator,
	day: int,
	scene: String,
	can_spawn: Callable
) -> void:
	_species = species
	_objects = objects
	_spawner = Spawner.new(rolls, random, can_spawn)
	_day = day
	_scene = scene

func roll_key(source_id: String, species: WildlifeDefinition) -> String:
	return "%s/%s/day-%d" % [species.source_key(), source_id, _day]

func needs_spawns() -> bool:
	for source in _objects.values():
		if source.state != "physical" or source.scene != _scene:
			continue

		for species in _species:
			if (
				species.matches_source(source, "level_visit")
				and not _spawner.has_attempted(roll_key(source.id, species))
			):
				return true

	return false

func spawn_for_scene() -> int:
	var spawned := 0

	for source in _objects.values().duplicate():
		if source.state == "physical" and source.scene == _scene:
			spawned += on_source_event(source, "level_visit")

	return spawned

func on_source_event(
	source: Dictionary, event: StringName, observer_position := Vector2.INF
) -> int:
	var spawned := 0

	for species in _species:
		if species.matches_source(source, event, observer_position):
			spawned += try_spawn(source, species)

	return spawned

func try_spawn(source: Dictionary, species: WildlifeDefinition) -> int:
	if source.scene != _scene or source.get("position", []).size() != 2:
		return 0

	var key := roll_key(source.id, species)

	var point := _spawner.try_find_spawn_cell(
		key,
		species.spawn_chance,
		WorldGridMath.position_of(source.position),
		species.card.footprint,
		species.spawn_offsets()
	)

	if not point.is_finite():
		return 0

	var id := "wildlife/" + key

	_objects[id] = {
		"id": id,
		"item": species.source_key(),
		"state": "physical",
		"card": "",
		"position": [point.x, point.y],
		"scene": _scene,
		"wildlife": true,
		"anchor": source.position.duplicate(),
		"generation_day": _day,
		"footprint": [species.card.footprint.x, species.card.footprint.y]
	}

	return 1

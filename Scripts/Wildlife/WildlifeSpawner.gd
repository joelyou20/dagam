class_name WildlifeSpawner
extends RefCounted
## Mutates only the supplied world records/rolls, inside the owner's transaction.
var _species: Array[WildlifeDefinition]
var _objects: Dictionary
var _rolls: Dictionary
var _random: RandomNumberGenerator
var _day: int
var _scene: String
var _can_spawn: Callable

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
	_rolls = rolls
	_random = random
	_day = day
	_scene = scene
	_can_spawn = can_spawn

func roll_key(source_id: String, species: WildlifeDefinition) -> String:
	return "%s/%s/day-%d" % [species.source_key(), source_id, _day]

func needs_spawns() -> bool:
	for source in _objects.values():
		if source.state != "physical" or source.scene != _scene:
			continue

		for species in _species:
			if (
				species.matches_source(source, "nearby")
				and not _rolls.has(roll_key(source.id, species))
			):
				return true

	return false

func spawn_for_scene() -> int:
	var spawned := 0

	for source in _objects.values().duplicate():
		if source.state == "physical" and source.scene == _scene:
			spawned += on_source_event(source, "nearby")

	return spawned

func on_source_event(source: Dictionary, event: String) -> int:
	var spawned := 0

	for species in _species:
		if species.matches_source(source, event):
			spawned += try_spawn(source, species)

	return spawned

func try_spawn(source: Dictionary, species: WildlifeDefinition) -> int:
	if source.scene != _scene or source.get("position", []).size() != 2:
		return 0

	var key := roll_key(source.id, species)

	if _rolls.has(key):
		return 0

	var roll := _random.randf()

	_rolls[key] = roll

	if roll >= species.spawn_chance:
		return 0

	var anchor := WorldGridMath.position_of(source.position)

	for offset in species.spawn_offsets():
		var point := WorldGridMath.snap(
			anchor + Vector2(offset) * WorldGridMath.CELL_SIZE, species.card.footprint
		)

		if not _can_spawn.call(point, "", species.card.footprint):
			continue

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

	return 0

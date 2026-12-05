class_name WorldSpriteSpawner
extends RefCounted

const SpriteFactory = preload("res://Scripts/Sprites/WorldSpriteFactory.gd")
## Mutates only the supplied world records/rolls, inside the owner's transaction.
var _sprites: Array[WorldSpriteResource]
var _objects: Dictionary
var _spawner: Spawner
var _day: int
var _scene: String

func _init(
	sprite: Array[WorldSpriteResource],
	objects: Dictionary,
	rolls: Dictionary,
	random: RandomNumberGenerator,
	day: int,
	scene: String,
	can_spawn: Callable
) -> void:
	_sprites = sprite
	_objects = objects
	_spawner = Spawner.new(rolls, random, can_spawn)
	_day = day
	_scene = scene

func roll_key(source_id: String, sprite: WorldSpriteResource) -> String:
	return "%s/%s/day-%d" % [sprite.sprite_key, source_id, _day]

func needs_spawns() -> bool:
	for source in _objects.values():
		if source.state != "physical" or source.scene != _scene:
			continue

		for sprite in _sprites:
			if (
				sprite.matches_source(source, "zone_visit")
				and not _spawner.has_attempted(roll_key(source.id, sprite))
			):
				return true

	return false

func spawn_for_zone_visit() -> int:
	var spawned := 0

	for source in _objects.values().duplicate():
		if source.state == "physical" and source.scene == _scene:
			spawned += on_source_event(source, "zone_visit")

	return spawned

func on_source_event(
	source: Dictionary, event: StringName, observer_position := Vector2.INF
) -> int:
	var spawned := 0

	for sprite in _sprites:
		if sprite.matches_source(source, event, observer_position):
			spawned += try_spawn(source, sprite)

	return spawned

func try_spawn(source: Dictionary, sprite: WorldSpriteResource) -> int:
	if source.scene != _scene or source.get("position", []).size() != 2:
		return 0

	var key := roll_key(source.id, sprite)

	var point := _spawner.try_find_spawn_cell(
		key,
		sprite.spawn_chance,
		GridMath.position_of(source.position),
		sprite.size_in_cells,
		sprite.spawn_offsets()
	)

	if not point.is_finite():
		return 0

	var id := "sprite/" + key

	_objects[id] = {
		"id": id,
		"item": sprite.sprite_key,
		"state": "physical",
		"card": "",
		"position": [point.x, point.y],
		"scene": _scene,
		"spawned_sprite": true,
		"anchor": source.position.duplicate(),
		"generation_day": _day,
		"footprint": [sprite.size_in_cells.x, sprite.size_in_cells.y]
	}

	return 1

static func for_zone(
	zone: Node2D,
	objects: Dictionary,
	cards: Dictionary,
	rolls: Dictionary,
	random: RandomNumberGenerator,
	day: int
) -> WorldSpriteSpawner:
	var placement := ZoneManager.new(zone, objects, cards)
	# Capture the placement helper strongly; a bound RefCounted method alone does not own it.
	var can_spawn := func(point, ignore, size):
		return placement.can_actor_enter_grid_cells(point, ignore, size)

	return WorldSpriteSpawner.new(
		SpriteFactory.sprite_resources(),
		objects,
		rolls,
		random,
		day,
		zone.scene_file_path,
		can_spawn
	)

static func discard_expired_rolls(rolls: Dictionary, day: int) -> void:
	for key in rolls.keys():
		var marker: int = key.rfind("/day-")

		if marker < 0:
			continue

		var generation: String = key.substr(marker + 5)

		if generation.is_valid_int() and int(generation) < day:
			rolls.erase(key)

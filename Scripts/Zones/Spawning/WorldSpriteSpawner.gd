class_name WorldSpriteSpawner
extends RefCounted

const SpriteFactory = preload("res://Scripts/Sprites/WorldSpriteFactory.gd")
## Mutates only the supplied world records/rolls, inside the owner's transaction.
var _sprites: Array[WorldSpriteResource]
var _objects: Dictionary
var _spawner: Spawner
var _can_spawn: Callable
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
	_spawner = Spawner.new(rolls, random)
	_can_spawn = can_spawn
	_day = day
	_scene = scene

func roll_key(source_id: String, sprite: WorldSpriteResource) -> String:
	return Spawner.attempt_key(sprite, "%s/%s" % [sprite.sprite_key, source_id], _day)

func needs_spawns() -> bool:
	for source in _objects.values():
		if source.state != "physical" or source.scene != _scene:
			continue

		for sprite in _sprites:
			if (
				sprite.matches_source(source, "zone_visit")
				and not _spawner.has_attempted(sprite, roll_key(source.id, sprite))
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

	if not _spawner.attempt(sprite, key):
		return 0

	var point := _find_spawn_cell(source, sprite)

	if not point.is_finite():
		return 0

	var id := "sprite/" + key

	if sprite.frequency == SpawnRule.TriggerFrequency.ALWAYS:
		var serial := 1

		while _objects.has(id):
			id = "sprite/%s/%d" % [key, serial]
			serial += 1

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
		"size_in_cells": [sprite.size_in_cells.x, sprite.size_in_cells.y]
	}

	return 1

func _find_spawn_cell(source: Dictionary, sprite: WorldSpriteResource) -> Vector2:
	var anchor := GridUtil.position_of(source.position)

	for offset in sprite.spawn_offsets():
		var point := GridUtil.snap(
			anchor + Vector2(offset) * GridUtil.CELL_SIZE, sprite.size_in_cells
		)

		if _can_spawn.call(point, "", sprite.size_in_cells):
			return point

	return Vector2.INF

static func for_zone(
	scene_path: String,
	objects: Dictionary,
	can_spawn: Callable,
	rolls: Dictionary,
	random: RandomNumberGenerator,
	day: int
) -> WorldSpriteSpawner:
	return WorldSpriteSpawner.new(
		SpriteFactory.sprite_resources(), objects, rolls, random, day, scene_path, can_spawn
	)

static func discard_expired_rolls(rolls: Dictionary, day: int) -> void:
	for key in rolls.keys():
		var marker: int = key.rfind("/day-")

		if marker < 0:
			continue

		var generation: String = key.substr(marker + 5)

		if generation.is_valid_int() and int(generation) < day:
			rolls.erase(key)

class_name Spawner
extends RefCounted
## Resolves one saved spawn attempt. The caller owns the spawned scene or record.

var _rolls: Dictionary
var _random: RandomNumberGenerator
var _can_spawn_at: Callable

func _init(rolls: Dictionary, random: RandomNumberGenerator, can_spawn_at: Callable) -> void:
	_rolls = rolls
	_random = random
	_can_spawn_at = can_spawn_at

func has_attempted(key: String) -> bool:
	return _rolls.has(key)

func try_find_spawn_cell(
	key: String, chance: float, anchor: Vector2, size_in_cells: Vector2i, offsets: Array[Vector2i]
) -> Vector2:
	if has_attempted(key):
		return Vector2.INF

	var roll := _random.randf()

	_rolls[key] = roll

	if roll >= chance:
		return Vector2.INF

	for offset in offsets:
		var point := WorldGridMath.snap(
			anchor + Vector2(offset) * WorldGridMath.CELL_SIZE, size_in_cells
		)

		if _can_spawn_at.call(point, "", size_in_cells):
			return point

	return Vector2.INF

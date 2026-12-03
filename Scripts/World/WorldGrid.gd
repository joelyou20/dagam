class_name WorldGrid
extends RefCounted
## Pixel coordinates shared by TileMapLayer terrain, item footprints and movement.
const CELL_SIZE := 32.0
const ONE := Vector2i.ONE

static func footprint(definition: String) -> Vector2i:
	var data: Array = AlchemyManager.items.get(definition, {}).get("footprint", [1, 1])

	return Vector2i(data[0], data[1])

static func cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))

static func object_footprint(object: Dictionary) -> Vector2i:
	var size: Array = object.get("footprint", [])

	return Vector2i(size[0], size[1]) if size.size() == 2 else footprint(object.item)

static func snap(point: Vector2, size := ONE) -> Vector2:
	var origin := Vector2i(
		floori(point.x / CELL_SIZE - size.x * 0.5 + 0.5),
		floori(point.y / CELL_SIZE - size.y * 0.5 + 0.5)
	)

	return (Vector2(origin) + Vector2(size) * 0.5) * CELL_SIZE

static func aligned(point: Vector2, size := ONE) -> bool:
	return point.is_equal_approx(snap(point, size))

static func cells(point: Vector2, size := ONE) -> Array[Vector2i]:
	var first := Vector2i((point / CELL_SIZE - Vector2(size) * 0.5).round())
	var result: Array[Vector2i] = []

	for x in range(size.x):
		for y in range(size.y):
			result.append(first + Vector2i(x, y))

	return result

static func overlap(a: Vector2, a_size: Vector2i, b: Vector2, b_size: Vector2i) -> bool:
	return cells(a, a_size).any(func(index): return index in cells(b, b_size))

static func position_of(data: Array) -> Vector2:
	return Vector2(data[0], data[1])

static func can_place(point: Vector2, size := ONE, ignore := "") -> bool:
	var player = PlayerManager.get_player_node()

	if not is_instance_valid(player) or not point.is_finite() or not aligned(point, size):
		return false

	if (
		player.global_position.distance_to(point) > CELL_SIZE * 5
		or overlap(point, size, snap(player.global_position), ONE)
	):
		return false

	for index in cells(point, size):
		var center := (Vector2(index) + Vector2.ONE * 0.5) * CELL_SIZE

		if not contains(center) or not supported(center, player):
			return false

	return not occupied(point, size, ignore)

static func supported(point: Vector2, player: CharacterBody2D) -> bool:
	return query().supported(point, player)

static func occupied(point: Vector2, size: Vector2i, ignore := "") -> bool:
	return query().occupied(point, size, ignore)

static func contains(point: Vector2) -> bool:
	return query().contains(point)

static func farmable(point: Vector2) -> bool:
	return query().farmable(point, PlayerManager.get_player_node())

static func query() -> RefCounted:
	return load("res://Scripts/World/SceneWorldQuery.gd").new(
		SceneManager.current_scene, AlchemyManager.ledger.objects, AlchemyManager.items
	)

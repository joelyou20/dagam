class_name WorldGrid
extends WorldGridMath
## Application queries over the shared grid geometry.

static func footprint(definition: String) -> Vector2i:
	var data: Array = AlchemyManager.items.get(definition, {}).get("footprint", [1, 1])

	return Vector2i(data[0], data[1])

static func object_footprint(object: Dictionary) -> Vector2i:
	var size: Array = object.get("footprint", [])

	return Vector2i(size[0], size[1]) if size.size() == 2 else footprint(object.item)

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

static func query() -> RefCounted:
	return load("res://Scripts/World/SceneWorldQuery.gd").new(
		SceneManager.current_scene, AlchemyManager.ledger.objects, AlchemyManager.items
	)

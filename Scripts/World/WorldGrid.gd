class_name WorldGrid
extends RefCounted
## Terrain texture cells, world footprints and placement share these world units.
const CELL_SIZE := 0.25
const SURFACE_OFFSET := 0.02
const ONE := Vector2i.ONE

static func footprint(definition: String) -> Vector2i:
	var data: Array = AlchemyManager.items.get(definition, {}).get("footprint", [1, 1])

	return Vector2i(data[0], data[1])

static func cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))

static func snap(point: Vector3, size := ONE) -> Vector3:
	var origin := Vector2i(
		floori(point.x / CELL_SIZE - size.x * 0.5 + 0.5),
		floori(point.z / CELL_SIZE - size.y * 0.5 + 0.5)
	)

	return Vector3(
		(origin.x + size.x * 0.5) * CELL_SIZE, point.y, (origin.y + size.y * 0.5) * CELL_SIZE
	)

static func aligned(point: Vector3, size := ONE) -> bool:
	var origin := point - Vector3(size.x, 0, size.y) * CELL_SIZE * 0.5

	return (
		is_equal_approx(origin.x / CELL_SIZE, roundf(origin.x / CELL_SIZE))
		and is_equal_approx(origin.z / CELL_SIZE, roundf(origin.z / CELL_SIZE))
	)

static func cells(point: Vector3, size := ONE) -> Array[Vector2i]:
	var first := Vector2i(
		roundi(point.x / CELL_SIZE - size.x * 0.5), roundi(point.z / CELL_SIZE - size.y * 0.5)
	)
	var result: Array[Vector2i] = []

	for x in range(size.x):
		for z in range(size.y):
			result.append(first + Vector2i(x, z))

	return result

static func overlap(a: Vector3, a_size: Vector2i, b: Vector3, b_size: Vector2i) -> bool:
	return (
		absf(a.y - b.y) < CELL_SIZE * 0.4
		and cells(a, a_size).any(func(index): return index in cells(b, b_size))
	)

static func position_of(data: Array) -> Vector3:
	return Vector3(data[0], data[1], data[2])

static func can_place(point: Vector3, size := ONE, ignore := "") -> bool:
	var player = PlayerManager.get_player_node()

	if not is_instance_valid(player) or not point.is_finite() or not aligned(point, size):
		return false

	if (
		player.global_position.distance_to(point) > CELL_SIZE * 5
		or overlap(point, size, snap(player.global_position), ONE)
	):
		return false

	for index in cells(point, size):
		var center := Vector3((index.x + 0.5) * CELL_SIZE, point.y, (index.y + 0.5) * CELL_SIZE)

		if not contains(center) or not supported(center, player):
			return false

	return not occupied(point, size, ignore)

static func supported(point: Vector3, player: CharacterBody3D) -> bool:
	return query().supported(point, player)

static func occupied(point: Vector3, size: Vector2i, ignore := "") -> bool:
	return query().occupied(point, size, ignore)

static func contains(point: Vector3) -> bool:
	return query().contains(point)

static func farmable(point: Vector3) -> bool:
	return query().farmable(point, PlayerManager.get_player_node())

static func query() -> RefCounted:
	# Resolve application services here; SceneWorldQuery itself is injectable in tests.
	return load("res://Scripts/World/SceneWorldQuery.gd").new(
		SceneManager.current_scene, AlchemyManager.ledger.objects, AlchemyManager.items
	)

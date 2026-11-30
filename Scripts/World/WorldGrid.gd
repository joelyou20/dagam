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
	var ray := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 0.1, point - Vector3.UP * 0.15, 1
	)

	ray.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)

	return (
		not hit.is_empty()
		and hit.collider.is_in_group("grid_floor")
		and hit.normal.y > 0.995
		and absf(point.y - hit.position.y - SURFACE_OFFSET) < 0.035
	)

static func occupied(point: Vector3, size: Vector2i, ignore := "") -> bool:
	for object in AlchemyManager.ledger.objects.values():
		if (
			object.id != ignore
			and object.state == "physical"
			and object.scene == SceneManager.current_scene.scene_file_path
			and AlchemyManager.items.get(object.item, {}).get("blocks_placement", true)
			and object.position.size() == 3
			and overlap(point, size, position_of(object.position), footprint(object.item))
		):
			return true

	for object in InventoryManager.world_items.values():
		if (
			object.scene == SceneManager.current_scene.scene_file_path
			and overlap(point, size, position_of(object.position), ONE)
		):
			return true

	for node in SceneManager.current_scene.get_tree().get_nodes_in_group("grid_obstacle"):
		if (
			node is Node3D
			and overlap(point, size, node.global_position, node.get_meta("footprint", ONE))
		):
			return true

	return false

static func contains(point: Vector3) -> bool:
	var scene = SceneManager.current_scene
	var region = scene.get_meta("grid_region", null) if is_instance_valid(scene) else null

	return region == null or region.contains(point)

static func farmable(point: Vector3) -> bool:
	var player = PlayerManager.get_player_node()

	if not is_instance_valid(player):
		return false

	var ray := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 0.1, point - Vector3.UP * 0.15, 1
	)

	ray.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)

	if hit.is_empty() or not hit.collider.is_in_group("farmable_floor"):
		return false

	for node in player.get_tree().get_nodes_in_group("unfarmable_area"):
		if node.contains(point):
			return false

	return true

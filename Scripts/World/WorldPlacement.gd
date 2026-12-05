class_name WorldPlacement
extends RefCounted
## Terrain and occupancy queries use only the explicitly supplied level.
var scene: Node
var records: Dictionary
var record_source: Callable
var cards_by_world_key: Dictionary

func _init(world: Node, objects_by_id: Dictionary, card_resources: Dictionary) -> void:
	scene = world
	records = objects_by_id
	cards_by_world_key = card_resources

func get_level_object_records() -> Array:
	if not is_instance_valid(scene):
		return []

	var current: Dictionary = record_source.call() if record_source.is_valid() else records

	return current.values().filter(func(object): return object.scene == scene.scene_file_path)

static func _configured_object_size_in_cells(world_key: String, cards: Dictionary) -> Vector2i:
	var size: Array = cards.get(world_key, {}).get("footprint", [1, 1])

	return Vector2i(size[0], size[1])

func has_ground_tile_at(point: Vector2) -> bool:
	return (
		is_instance_valid(scene)
		and scene.has_method("contains_point")
		and scene.contains_point(point)
	)

func has_placement_obstacle_in_cells(point: Vector2, size: Vector2i, ignore := "") -> bool:
	for object in get_level_object_records():
		if (
			object.id != ignore
			and object.state == "physical"
			and cards_by_world_key.get(object.item, {}).get("blocks_placement", true)
			and object.position.size() == 2
			and WorldGridMath.overlap(
				point,
				size,
				WorldGridMath.position_of(object.position),
				get_placed_object_size_in_cells(object, cards_by_world_key)
			)
		):
			return true

	if not is_instance_valid(scene):
		return false

	for node in scene.find_children("*", "Node2D", true, false):
		if (
			node.is_in_group("grid_obstacle")
			and WorldGridMath.overlap(
				point, size, node.global_position, node.get_meta("footprint", Vector2i.ONE)
			)
		):
			return true

	return false

func is_ground_walkable_at(point: Vector2) -> bool:
	return has_ground_tile_at(point) and scene.is_walkable(point)

static func get_placed_object_size_in_cells(object: Dictionary, cards: Dictionary) -> Vector2i:
	var dimensions: Array = object.get("footprint", [])

	return (
		Vector2i(dimensions[0], dimensions[1])
		if dimensions.size() == 2
		else _configured_object_size_in_cells(object.item, cards)
	)

func can_actor_enter_grid_cells(point: Vector2, ignore := "", size := Vector2i.ONE) -> bool:
	if not point.is_finite() or not WorldGridMath.aligned(point, size):
		return false

	for index in WorldGridMath.cells(point, size):
		var center := (Vector2(index) + Vector2.ONE * 0.5) * WorldGridMath.CELL_SIZE

		if not is_ground_walkable_at(center):
			return false

	return not has_placement_obstacle_in_cells(point, size, ignore)
